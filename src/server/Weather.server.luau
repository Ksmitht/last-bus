-- Weather: rolled each round when Phase becomes "Starting" (or on the first Night of a round if Starting was skipped).
-- Sets Night attr Weather [Clear|Rain|Fog|FullMoon] and nudges Lighting relative to the base values build.luau set.
-- Tests may set Night attr WeatherNext to force the next roll.
local Lighting=game:GetService("Lighting")
local Storage=game:GetService("ReplicatedStorage")
local night=Storage:WaitForChild("Night")
local rng=Random.new()
local mist=Lighting:FindFirstChildOfClass("Atmosphere")
local sky=Lighting:FindFirstChildOfClass("Sky")
local film=Lighting:FindFirstChild("Midnight film")
local base={
 Brightness=Lighting.Brightness,Ambient=Lighting.Ambient,OutdoorAmbient=Lighting.OutdoorAmbient,
 ExposureCompensation=Lighting.ExposureCompensation,
 FogColor=Lighting.FogColor,Density=mist and mist.Density,Haze=mist and mist.Haze,Offset=mist and mist.Offset,Color=mist and mist.Color,
 Moon=sky and sky.MoonAngularSize,Stars=sky and sky.StarCount,
 Saturation=film and film.Saturation,Tint=film and film.TintColor,
}
local function restore()
 Lighting.Brightness=base.Brightness Lighting.Ambient=base.Ambient Lighting.OutdoorAmbient=base.OutdoorAmbient
 Lighting.ExposureCompensation=base.ExposureCompensation
 Lighting.FogColor=base.FogColor
 if mist then mist.Density=base.Density mist.Haze=base.Haze mist.Offset=base.Offset mist.Color=base.Color end
 if sky then sky.MoonAngularSize=base.Moon sky.StarCount=base.Stars end
 if film then film.Saturation=base.Saturation film.TintColor=base.Tint end
end
local function shift(c,dr,dg,db)
 return Color3.fromRGB(math.clamp(c.R*255+dr,0,255),math.clamp(c.G*255+dg,0,255),math.clamp(c.B*255+db,0,255))
end
local looks={
 Clear=function() end,
 Rain=function()
  Lighting.Brightness=base.Brightness*.78
  Lighting.FogColor=Color3.fromRGB(29,39,52)
  Lighting.OutdoorAmbient=shift(base.OutdoorAmbient,-8,-4,4)
  if mist then mist.Density=math.min(base.Density+.08,.6) mist.Haze=base.Haze+.5 mist.Color=shift(base.Color,-12,-8,0) end
  if sky then sky.StarCount=0 end
 end,
 Fog=function()
  -- Thicker mist, but lift ambient a touch so streets stay readable.
  Lighting.Ambient=shift(base.Ambient,3,4,4)
  Lighting.FogColor=Color3.fromRGB(46,59,61)
  Lighting.ExposureCompensation=base.ExposureCompensation+.1
  if mist then mist.Density=math.min(base.Density+.17,.6) mist.Haze=base.Haze+1.1 mist.Offset=base.Offset+.12 end
  if sky then sky.StarCount=math.floor(base.Stars*.3) end
 end,
 FullMoon=function()
  Lighting.Brightness=base.Brightness+.27
  Lighting.FogColor=Color3.fromRGB(45,56,72)
  Lighting.OutdoorAmbient=shift(base.OutdoorAmbient,8,11,16)
  if mist then mist.Density=math.max(base.Density-.07,.1) end
  if sky then sky.MoonAngularSize=base.Moon*1.65 end
  if film then film.TintColor=shift(base.Tint,-10,-4,0) end
 end,
}
local weights={{"Clear",40},{"Rain",25},{"Fog",20},{"FullMoon",15}}
local primed=false
local function cover()
 local clouds=workspace.Terrain:FindFirstChildOfClass("Clouds")
 if not clouds then return end
 local look=night:GetAttribute("Weather")
 clouds.Cover=({Rain=.76,Fog=.69,FullMoon=.38})[look] or .52
 clouds.Density=({Rain=.57,Fog=.41,FullMoon=.23})[look] or .34
end
night:GetAttributeChangedSignal("Weather"):Connect(cover)
workspace:GetAttributeChangedSignal("TerrainReady"):Connect(cover)
local function roll()
 local pick=night:GetAttribute("WeatherNext")
 if typeof(pick)~="string" or not looks[pick] then
  local total,n=0,rng:NextNumber(0,100)
  for _,w in weights do
   total+=w[2]
   if n<=total then pick=w[1] break end
  end
 end
 night:SetAttribute("WeatherNext",nil)
 restore()
 looks[pick or "Clear"]()
 night:SetAttribute("Weather",pick or "Clear")
end
night:GetAttributeChangedSignal("Phase"):Connect(function()
 local phase=night:GetAttribute("Phase")
 if phase=="Starting" then roll() primed=true
 elseif phase=="Night" then
  if not primed then roll() end
  primed=false
 end
end)
night:SetAttribute("Weather","Clear")
if night:GetAttribute("Phase")=="Night" then roll() end
