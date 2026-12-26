-- Run with tools/lune.exe run assets/roomtone. Original environmental Foley only.
-- These are local review sources. Deliberately leave the shipping manifest untouched.
local fs=require("@lune/fs")
local rate=44100
local pi=math.pi
local sin,cos,exp=math.sin,math.cos,math.exp
local tau=2*pi
local folder="assets/audio/rooms"
if not fs.isDir(folder) then fs.writeDir(folder) end

-- Two-pole bandpass with a zero at both DC and Nyquist. Normalise noise energy
-- so the coefficients for a narrow vent and a wide spray have comparable gain.
local function band(hz,width)
 local w=tau*hz/rate
 local alpha=math.sin(w)*width/(2*hz)
 local a,b=2*cos(w)/(1+alpha),(1-alpha)/(1+alpha)
 local gain=math.sqrt(alpha/(1+alpha))
 local x1,x2,y1,y2=0,0,0,0
 return function(x)
  local y=gain*(x-x2)+a*y1-b*y2
  x2,x1,y2,y1=x1,x,y1,y
  return y
 end
end

-- Two passes remove the bright hiss above each enclosure's useful bandwidth.
local function damp(hz)
 local k=1-exp(-tau*hz/rate)
 local x,y=0,0
 return function(v)
  x+=k*(v-x)
  y+=k*(x-y)
  return y
 end
end

local function render(name,seconds,seed,make)
 local function air()
  seed=seed*16807%2147483647
  return seed/1073741824-1
 end
 local sample,cutoff=make(air)
 local filter=damp(cutoff)
 local count,fade=seconds*rate,rate
 local data=buffer.create((count+fade)*4)
 local prev,hp=0,0
 -- Warm up resonators and reject subsonic energy before wrapping the tail.
 for i=-rate,count+fade-1 do
  local x=filter(sample(i/rate))
  hp=.992*hp+x-prev
  prev=x
  if i>=0 then buffer.writef32(data,i*4,hp) end
 end
 local sum,peak=0,0
 for i=0,count-1 do
  local y=buffer.readf32(data,i*4)
  if i<fade then
   local a=pi*.5*i/fade
   y=y*sin(a)+buffer.readf32(data,(i+count)*4)*cos(a)
   buffer.writef32(data,i*4,y)
  end
  sum+=y*y
  peak=math.max(peak,math.abs(y))
 end
 local gain=math.min(.065/math.sqrt(sum/count),.71/peak)
 local pcm=buffer.create(count*2)
 local square,worst=0,0
 for i=0,count-1 do
  local n=math.round(32767*gain*buffer.readf32(data,i*4))
  buffer.writei16(pcm,i*2,n)
  if i>0 then worst=math.max(worst,math.abs(n-buffer.readi16(pcm,i*2-2))) end
  square+=n*n
 end
 local seam=math.abs(buffer.readi16(pcm,0)-buffer.readi16(pcm,2*count-2))
 assert(seam<worst and peak*gain<.72 and square>0,name)
 local header=string.pack("<c4I4c8I4I2I2I4I4I2I2c4I4","RIFF",36+2*count,"WAVEfmt ",16,1,1,rate,2*rate,2,16,"data",2*count)
 fs.writeFile(folder.."/"..name..".wav",header..buffer.tostring(pcm))
 print(string.format("%s %ds RMS %.1f dBFS peak %.1f dBFS seam %d / max step %d",name,seconds,
  10*math.log10(square/count/32767^2),20*math.log10(peak*gain),seam,worst))
end

-- Supply vent, tired ballast and the slow cycling of a pressure regulator.
render("WardAir",11,147,function(air)
 local supply,fan,valve=band(480,340),band(173,57),band(2450,840)
 return function(t)
  local x=air()
  local hiss=(.5+.5*sin(tau*t*3/11+.26*sin(tau*t/11)))^4
  local ballast=sin(tau*120*t+.024*sin(tau*t/11))
  return .39*fan(x)+.25*supply(x)+.52*hiss*valve(air())+.18*ballast+.08*ballast^5
 end,3100
end)

-- Shallow flow, distant pipe resonance and bubbles breaking at the grating.
render("DrainRun",13,230,function(air)
 local pipe,spray,flow=band(207,88),band(2300,1340),band(710,492)
 local depth,bursts=0,{}
 for i=1,12 do bursts[i]={0,0,0} end
 local nextSlot=1
 return function(t)
  local x=air()
  depth=depth*.9996+.0004*x
  local ripple=.72+math.clamp(depth*19,-.45,.66)
  if air()>.9983 then
   local b=bursts[nextSlot]
   b[1],b[2],b[3]=0,tau*(940+640*air())/rate,.47+.3*air()
   nextSlot=nextSlot%#bursts+1
  end
  local bubbles=0
  for _,b in bursts do
   if b[3]<.0001 then continue end
   b[1]+=b[2]
   b[2]*=1.00028
   b[3]*=.9986
   bubbles+=sin(b[1])*b[3]
  end
  return .42*pipe(x)+.33*flow(x)+ripple*(.2*spray(air())+.84*bubbles)
 end,3200
end)

-- Unattended dispatch desk. Short noise-floor swells, no voice or radio calls.
render("DispatchFan",10,63,function(air)
 local housing,blower,static=band(320,74),band(912,560),band(2280,1190)
 return function(t)
  local x=air()
  local squelch=exp(-((t-2.3)/.48)^2)+.57*exp(-((t-7.18)/.24)^2)
  return .39*housing(x)+.18*blower(x)+(.03+.77*squelch)*static(air())+.14*sin(tau*180*t)
 end,3900
end)

-- Wind squeezing past the sash and rattling loose locker metal.
render("LockerDraft",12,831,function(air)
 local hall,slot,sheet=band(354,286),band(723,31),band(1270,122)
 return function(t)
  local wind=(.5+.5*sin(tau*t/6+.65*sin(tau*t/12)))^2
  local x=air()
  return (.45+.33*wind)*hall(x)+.38*wind*slot(x)+.31*sheet(air()*wind^4)
 end,1320
end)

-- Two close blower speeds drive slow beating inside the steel enclosures.
render("SealPlant",12,418,function(air)
 local motor,duct,airflow=band(135,46),band(292,134),band(1150,721)
 return function(t)
  local x=air()
  local vane=tau*96*t+.28*sin(tau*t/6)
  local bearing=sin(vane)+.76*sin(vane+tau*t*5/12)+.27*sin(3*vane)
  return .33*bearing+.41*motor(x)+.17*duct(x)+.16*airflow(air())*(.8+.2*sin(vane))
 end,1180
end)

-- Stone void with long diffuse air returns and fine grit carried by the draft.
render("VaultAir",14,922,function(air)
 local low,high,grit=band(155,77),band(398,54),band(3270,1120)
 local taps={}
 for i,d in {1787,2371,3023,3907} do taps[i]={buffer.create(d*4),d,0} end
 return function(t)
  local x=air()
  local gust=(.5+.5*sin(tau*t/7+sin(tau*t/14)))^2
  local dry=.62*low(x)+.21*high(x)*gust+.12*grit(air())*gust^3
  local tail=0
  for i,v in taps do
   local old=buffer.readf32(v[1],v[3]*4)
   buffer.writef32(v[1],v[3]*4,dry+old*(.76-.04*i))
   v[3]=(v[3]+1)%v[2]
   tail+=old
  end
  return .52*dry+.17*tail
 end,840
end)

-- Vending compressor, coolant and the light-box transformer in the warm arcade.
render("ColaCooler",10,523,function(air)
 local fan,mount,coolant=band(560,360),band(251,80),band(1590,628)
 return function(t)
  local x=air()
  local load=.72+.21*sin(tau*t/10)+.055*sin(tau*2*t)
  local hum=sin(tau*120*t)+.32*sin(tau*240*t+.31)
  return .27*fan(x)+load*(.28*mount(x)+.35*hum)+.19*coolant(air())*(1-load)
 end,2100
end)
