// Transit tokens. Coordinates start at the centre of a 512-unit die.
function token(id){
 const [pale,light,mid,deep]={
  FirstEscape:["#fff5cd","#ffbe54","#b95b29","#541f21"],
  Rescuer:["#fff2d7","#ff8865","#bc3342","#491b33"],
  NeverSeen:["#e5fff8","#7ee0d3","#227b87","#112f4c"],
  Survivor10:["#ffefb1","#ebb965","#985b34","#49274a"]
 }[id];
 const ink="#07151e";
 const metal=linear(-160,-174,120,214,pale,light,mid,pale,light,mid);
 g.scale(2,2);g.translate(256,256);
 rect(-256,-256,512,512,ink);
 const circle=(r,c)=>disc(0,0,r,r,c);
 const spark=(x,y,s,c)=>{
  g.save();g.translate(x,y);g.scale(s,s);
  path("M0 -1 L.16 -.19 .76 0 .16 .19 0 1 -.16 .19 -.76 0 -.16 -.19Z",c);g.restore();
 };
 circle(247,metal);circle(239,ink);circle(230,metal);circle(226,ink);
 for(let j=0;j<96;j++){
  g.save();g.rotate(j*tau/96);
  rect(-1.5,202,3,j%4===0?19:9,j%4===0?pale:mid);g.restore();
 }
 circle(201,metal);circle(196,ink);circle(190,linear(0,-190,0,174,deep,mid,deep,ink));
 g.save();g.beginPath();g.arc(0,0,190,0,tau);g.clip();
 glow(0,-50,180,182,light,.85);
 for(let i=0;i<85;i++){
  const x=rnd(-182,182),y=rnd(-177,24);
  if(i%10)disc(x,y,1,1,pale);else spark(x,y,6,pale);
 }
 // Fir boughs in two planes behind the central symbol.
 for(let j=0;j<2;j++) for(let x=-210;x<=220;x+=rnd(14,28)){
  const y=97-Math.abs(x)*.53+rnd(-70,0)+j*23;
  for(let i=0;i<6;i++){
   const d=i*3+9,h=y+i*23;
   path(`M${x} ${h} l${d} 50 -${d} -7 -${d} 7 Z`,j?ink:deep);
  }
 }
 for(let j=0;j<42;j++)disc(rnd(-180,180),rnd(40,164),rnd(30,160),rnd(1,6),light+"19");
 if(id==="FirstEscape"){
  path("M-105 102 L-109 -69 Q-108 -124 -70 -127 Q0 -137 70 -127 Q108 -124 109 -69 L105 102Z",linear(0,-130,0,105,pale,light,mid,light),ink,9);
  rect(-77,-111,154,42,ink);print("07",0,-76,49,29,pale);
  both(()=>{
   path("M5 -55 H91 L93 30 H5 Z",linear(0,-54,0,35,deep,ink),ink,6);
   path("M11 -48 H58 L17 17 H11Z",pale+"33");
   stroke(14,26,62,-2,ink,6);
   path("M99 -52 H130 V-13",null,ink,10);
   rect(119,-47,24,49,ink);rect(125,-41,10,31,light);
   rect(63,93,33,34,ink);
   path("M77 61 L41 200 192 200 93 61Z",light+"52");
   disc(81,65,22,22,ink);glow(81,65,69,65,light);disc(81,65,15,15,"#fffbe6");
   stroke(28,105,46,169,pale+"8c",4);
  });
  for(let y=49;y<84;y+=11)rect(-44,y,88,6,ink);
  rect(-117,94,234,15,ink);rect(-107,98,214,3,pale);
 }else if(id==="Rescuer"){
  glow(0,-54,146,140,light);
  path("M-31 -142 H31 V-88 H85 V-26 H31 V28 H-31 V-26 H-85 V-88 H-31Z",mid,ink,9);
  path("M-14 -125 H14 V-71 H68 V-43 H14 V11 H-14 V-43 H-68 V-71 H-14Z",pale);
  both(()=>{
   // Cupped palms, bent thumbs, contrasting hems.
   path("M24 106 Q-6 62 32 48 L83 21 Q103 6 110 -22 L122 -60 Q129 -78 145 -65 Q151 -60 148 -40 L138 31 Q137 53 115 72 L79 112 79 126Z",pale,ink,9);
   path("M19 86 Q8 61 36 48 L82 16 Q105 4 111 22 Q116 33 101 47 L66 74",pale,ink,8);
   path("M43 99 L95 62 131 17 124 42 72 106Z",light);
   path("M6 104 L91 86 111 165 19 182Z",mid,ink,8);
   stroke(19,116,88,102,pale,7);spark(108,-100,15,pale);
  });
 }else if(id==="NeverSeen"){
  disc(0,-44,106,106,pale);
  disc(36,-75,88,88,deep);
  spark(42,-99,29,pale);spark(84,-56,12,light);
  path("M-169 10 Q0 -122 169 10 Q0 164 -169 10Z",mid,ink,10);
  both(()=>{
   path("M0 20 Q95 23 170 -8 Q147 40 101 51 L0 74Z",ink);
   for(let i=0;i<4;i++){
    const x=i*32+17,y=67-i*i*2.47;
    path(`M${x-13} ${y-16} l${26} -8 -${11-i*5} 60Z`,light);
   }
  });
  path("M-169 -6 Q0 94 169 -6 Q0 143 -169 -6Z",pale);
  spark(0,141,19,light);
 }else{
  g.rotate(-.22);
  path("M-150 -94 H150 V-27 A27 27 0 0 0 150 27 V94 H-150 V27 A27 27 0 0 0 -150 -27Z",metal,ink,10);
  rect(-111,-75,222,150,ink);
  print("10",0,58,169,115,linear(0,-56,0,60,pale,light));
  both(()=>{
   for(let i=0;i<5;i++)disc(130,i*10+34,3,3,ink);
  });
  spark(0,132,22,pale);
  for(let i=-2;i<=2;i++)spark(i*33,-129+Math.abs(i)*6,i===0?22:12,pale);
 }
 g.restore();
 for(const a of [0,Math.PI/2,Math.PI,3*Math.PI/2]){
  g.rotate(a);disc(0,-214,13,13,ink);spark(0,-214,12,pale);g.rotate(-a);
 }
 grain(22);
}
