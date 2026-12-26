-- tools/lune run assets/valley. Original mono Foley and calls, dry for the runtime valley mix.
local fs=require("@lune/fs")
local serde=require("@lune/serde")
local rate,tau=44100,math.pi*2
local exp,sin=math.exp,math.sin
local manifest={}
for _,entry in serde.decode("json",fs.readFile("assets/manifest.json")) do
 if not entry.file:find("^assets/audio/Valley") then table.insert(manifest,entry) end
end
if not fs.isDir("assets/audio") then fs.writeDir("assets/audio") end
local seed=89
local function noise()
 seed=seed*16807%2147483647
 return seed/1073741824-1
end
local function clip(name,duration,fn)
 local samples,peak={},0
 local n=math.floor(rate*duration)
 for i=1,n do
  local v=fn(i/rate,i/n)*math.min(1,(n-i)/1200,i/36)
  peak=math.max(peak,math.abs(v))
  samples[i]=v
 end
 local bytes=buffer.create(2*n)
 local sum=0
 for i,v in samples do
  local drive=duration>1.8 and .69 or 1.85
  local y=.83*math.tanh(drive*v/peak)
  sum+=y*y
  buffer.writei16(bytes,(i-1)*2,math.round(32767*y))
 end
 local file="assets/audio/Valley"..name..".wav"
 local header=string.pack("<c4I4c8I4I2I2I4I4I2I2c4I4","RIFF",36+2*n,"WAVEfmt ",16,1,1,rate,2*rate,2,16,"data",2*n)
 fs.writeFile(file,header..buffer.tostring(bytes))
 table.insert(manifest,{file=file,name="Valley"..name,type="Audio"})
 print(name,duration,"s",math.round(10*math.log10(sum/n)),"dB RMS")
end
-- Formant resonances excited by a glottal pulse train and filtered air.
local function resonance(f,width)
 local r=exp(-math.pi*width/rate)
 local a,b=2*r*math.cos(tau*f/rate),r*r
 local x,y=0,0
 return function(input)
  local v=input*(1-r)+a*x-b*y
  x,y=v,x
  return v
 end
end
for _,high in {false,true} do
 local low=resonance(high and 780 or 455,135)
 local mid=resonance(high and 1420 or 1060,184)
 local top=resonance(high and 2750 or 2120,280)
 local phase,jitter=0,0
 clip(high and "Scream" or "Wail",high and 1.87 or 3.67,function(t,u)
  jitter=jitter*.989+.011*noise()
  local glide=high and (330+181*sin(u^(.58)*3.46)+51*sin(t*7)) or (183+106*sin(u*4.1)+12*sin(t*6))
  local hz=glide*(1+.025*sin(34*t+sin(7*t))+.28*jitter)
  phase+=hz*tau/rate
  local voice=math.tanh(2.7*sin(phase)+.81*sin(phase*2)+.43*sin(phase*.5))+.21*noise()
  local env=(1-exp(-t*(high and 21 or 3.9)))*(1-u)^.64
  env*=.84+.16*sin(16*t+sin(11*t))+.075*sin(71*t)
  return (low(voice)+1.47*mid(voice)+1.25*top(voice))*env
 end)
end
-- A hollow board and a cluster of splinters breaking under tension.
local function strike(t,f)
 if t<0 then return 0 end
 return sin(tau*f*t)*exp(-20*t)+.65*sin(tau*f*2.38*t)*exp(-42*t)
  +(.45*sin(tau*f*5.73*t)+noise())*exp(-176*t)
end
clip("Knock",.55,function(t) return strike(t,146)+.38*strike(t-.004,222) end)
local debris=resonance(1830,1040)
clip("Snap",.97,function(t)
 local v=0
 for i,at in {.003,.078,.117,.135,.143,.176,.197,.3,.407,.57} do
  local d=t-at
  if d>=0 then
   local gain=i==4 and 1 or .39/(1+math.abs(i-4)*.24)
   v+=gain*(strike(d,315+(i*259)%730)+2.1*noise()*exp(-36*d))
  end
 end
 return v+.49*debris(v)
end)
clip("Pulse",1.15,function(t)
 local phase=tau*(689*t+3.4*(1-exp(-68*t))-14*t*t)
 local pulse=(sin(phase)+.29*sin(phase*1.51))*exp(-5.3*t)
 return pulse+.28*sin(phase*.979)*exp(-3.5*t)+1.34*sin(tau*(77*t+1-exp(-42*t)))*exp(-11*t)
end)
-- Two larynges sharing one breath. Uneven subharmonics from the lower
-- folds interrupt the vowel above them. Slide from closed oo to open ah
-- and finally back into air. The last take starts with a long wet rasp.
for take,name in {"Plea","Bawl","Choke"} do
 local rasp=take==3
 local chest,oral,hiss=resonance(136,90),resonance(458,186),resonance(2050,1000)
 local oo,ah,front,edge=resonance(380,107),resonance(875,159),resonance(1380,211),resonance(2950,300)
 local slow,fast,drift,flutter=0,0,0,0
 clip(name,({3.84,3.22,2.91})[take],function(t,u)
  local air=noise()
  drift=.997*drift+.003*air
  flutter=.966*flutter+.034*noise()
  local strain=sin(t*32+2*sin(7*t))
  local effort=sin(math.pi*u^.76)^.7
  local sob=math.exp(-((u-(take==2 and .39 or .61))/.065)^2)
  local vowel=math.clamp((u-(rasp and .44 or .08))*5,0,1)*(1-.74*sob)*math.min(1,(1-u)*4)
  local base=43+take*5+effort*28+8*sin(t*6+take)+82*drift+29*flutter
  slow+=tau*base/rate
  local pitch=193+vowel*(take==1 and 265 or 193)+46*sin(t*5+take)+strain*13+360*drift+31*flutter
  fast+=tau*pitch/rate
  local split=.5+.5*sin(slow*.48+1.3*sin(17*t))
  local throat=math.tanh(3*sin(slow)+1.75*sin(.5*slow)+.9*air)
  local low=chest(throat)*.058+oral(throat*split)*.26
  local jet=(.25+.75*split^3)*air
  local spit=hiss(jet)*1.9
  local glottis=math.tanh(2*sin(fast)+.8*sin(fast*2)+.55*sin(fast*.5))+.23*air
  local cry=oo(glottis)*.15*(1-vowel)+ah(glottis)*.32*vowel+front(glottis)*.39+edge(glottis)*.46
  local breakUp=.81+.19*strain+.18*sin(slow*.49)
  return effort*((rasp and .15 or .69)*low+spit*(rasp and .87 or .37)
   +cry*breakUp*(.12+vowel)*(rasp and math.min(1,u^3*5) or 1))
 end)
end
-- Heel, sole and grit. Short metallic transients share the same resonators
-- but the arc has a collapsing mains buzz and a spray of re-strikes.
local grit=resonance(1230,810)
clip("Heel",.83,function(t)
 return strike(t,83)+.56*strike(t-.043,152)+grit(noise())*math.exp(-16*t)
  +.26*strike(t-.117,420)+.13*strike(t-.156,514)
end)
clip("Bolt",.65,function(t)
 local sweep=math.max(0,1-math.abs(t-.2)*5.7)
 return .62*strike(t,493)+.44*grit(noise())*sweep*(1+.5*sin(t*271))
  +strike(t-.32,247)+.7*strike(t-.346,667)+.31*strike(t-.41,858)
end)
clip("Arc",1.09,function(t)
 local snap=noise()*(.58+.42*sin(tau*120*t))
 local v=0
 for _,start in {.001,.047,.091,.104,.16,.193,.296,.41} do
  local d=t-start
  if d>=0 then v+=(2.2*snap+strike(d,105+start*512))*exp(-46*d-start*3) end
 end
 return v+.78*strike(t-.046,71)+.56*sin(tau*120*t)*exp(-7*t)
end)
fs.writeFile("assets/manifest.json",serde.encode("json",manifest,true).."\n")
