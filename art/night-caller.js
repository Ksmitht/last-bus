// Hand-drawn key art for Last Bus. All coordinates are in the print's local space.
const canvas=document.querySelector("canvas"), g=canvas.getContext("2d",{alpha:false});
const W=canvas.width, H=canvas.height, tau=2*Math.PI;
let seed=725141;
const rnd=(a=0,b=1)=>a+(b-a)*((seed=seed*16807%2147483647)/2147483647);
function gradient(fill,colours) {
  colours.forEach((v,i)=>fill.addColorStop(i/(colours.length-1),v));
  return fill;
}
const linear=(x,y,u,v,...cols)=>gradient(g.createLinearGradient(x,y,u,v),cols);
function rect(x,y,w,h,c){g.fillStyle=c;g.fillRect(x,y,w,h)}
function disc(x,y,w,h,c,angle=0){
  g.beginPath();g.ellipse(x,y,w,h,angle,0,tau);g.fillStyle=c;g.fill();
}
function glow(x,y,w,h,colour,alpha=1) {
  g.save();g.translate(x,y);g.scale(w,h);g.globalAlpha*=alpha;
  const light=gradient(g.createRadialGradient(0,0,0,0,0,1),[colour,colour+"66",colour+"18",colour+"00"]);
  rect(-1,-1,2,2,light);g.restore();
}
function path(d,fill,line,width=1) {
  const p=new Path2D(d);
  if(fill){g.fillStyle=fill;g.fill(p)}
  if(line){g.strokeStyle=line;g.lineWidth=width;g.stroke(p)}
  return p;
}
function stroke(x,y,u,v,c,w=1) {
  g.beginPath();g.moveTo(x,y);g.lineTo(u,v);g.lineWidth=w;g.strokeStyle=c;g.stroke();
}
function both(fn){for(const s of [-1,1]){g.save();g.scale(s,1);fn(s);g.restore()}}
function print(text,x,y,width,height,c,font="Impact"){
  g.save();g.translate(x,y);g.font='100px "'+font+'", "Arial Black", sans-serif';
  g.textAlign="center";g.textBaseline="alphabetic";const m=g.measureText(text);
  g.scale(width/m.width,height/m.actualBoundingBoxAscent);g.fillStyle=c;g.fillText(text,0,0);g.restore();
}
function grain(amount) {
  const image=g.getImageData(0,0,W,H),bytes=image.data;
  for(let j=0;j<bytes.length;j+=4){
    const fog=(rnd()+rnd()+rnd()-1.5)*amount*(.32+Math.min(1,bytes[j+1]/82));
    bytes[j]+=fog;bytes[j+1]+=fog;bytes[j+2]+=fog;
  }
  g.putImageData(image,0,0);
}
function branch(x,y,l,a,w,c,depth){
  const u=x+Math.sin(a)*l,v=y-Math.cos(a)*l;
  if(w>4)disc(u,v,w*.49,w*.49,c);
  stroke(x,y,u,v,c,w);
  if(depth<1)return;
  branch(u,v,l*rnd(.57,.84),a+rnd(-.19,.22),w*.68,c,depth-1);
  branch(u,v,l*rnd(.35,.86),a+(rnd()<.5?-1:1)*rnd(.32,.99),w*.42,c,depth-1);
}
function forest(x,y,w,h,c,n,lean=0) {
  for(let i=0;i<n;i++) {
    const u=x+rnd(0,w),s=h*rnd(.35,1.16);
    branch(u,y,s*.32,lean+rnd(-.21,.21),s*.021,c,6);
  }
}
function fog(x,y,w,h,c,n){
  for(let i=0;i<n;i++) glow(x+rnd(0,w),y+rnd(-h,h),rnd(w*.08,w*.36),h*rnd(.3,1.25),c,rnd(.045,.17));
}
// Split nasal bones and the two socket rims are separate planes. A second
// cast shadow falls down the muzzle from the orbital ridge.
function skull(x,y,s,tilt,eye=1){
  g.save();g.translate(x,y);g.rotate(tilt);g.scale(s,s);
  glow(-4,41,155,228,"#030609",.95);
  const edge="#e2dec3";
  const base=linear(-103,-59,88,54,"#f9ecc5","#c6c2a8","#878e7e","#5c6965","#273b3f");
  const outline="M-101 -26 Q-90 -93 -41 -104 Q-17 -113 -4 -106 L8 -108 Q78 -108 93 -41 L104 -19 L102 21 L80 62 L59 72 L43 112 L34 166 L25 193 L18 191 L16 201 L5 197 L-10 204 L-22 200 L-32 173 L-39 130 L-53 90 L-76 63 L-99 43 L-108 13 Z";
  const skullShape=path(outline,base,"#182526",1.5);
  g.save();g.clip(skullShape);
  glow(-38,-66,114,134,"#eee7c9",.84);
  glow(63,19,113,190,"#09181d",.81);
  for(let i=0;i<3500;i++){
    const u=rnd(-108,108),v=rnd(-112,207);
    disc(u,v,rnd(.09,1.16),rnd(.08,1.45),i%2?"#07121328":"#fffbd420");
  }
  for(let j=0;j<86;j++){
    const u=rnd(-104,107),v=rnd(-113,40);
    stroke(u,v,u*.85,v+rnd(15,68),"#282e2921",rnd(.15,1.3));
  }
  g.restore();
  path("M-98 -33 Q-67 -113 -6 -106 Q-86 -80 -70 -38 L-99 -1Z","#ffefcc77");
  path("M-26 -90 Q4 -110 54 -87 L74 -56 L48 -69 L22 -56 L4 -29 L-13 -53Z","#f7eac830");
  both(side=>{
    const lit=side===-1;
    const rim=linear(35,-32,105,28,...(lit?["#79745a","#eee1bd","#807a63"]:["#64736b","#46504a","#121e22"]));
    path("M29 -12 Q59 -56 99 -38 L112 -21 L106 11 L92 45 L69 68 L43 63 L33 47 L47 51 Q90 54 96 -3 Q59 -17 42 19Z",rim);
    path("M103 8 L87 47 L62 55 L52 50 L53 65 L40 94 L50 85 L68 76 L99 48 L109 21 Z",lit?"#b0a68a":"#53665f");
    path("M92 28 L85 50 L59 68 L71 48 Z","#152224");
    path("M30 13 Q20 -16 47 -30 Q98 -56 101 -7 Q101 29 72 43 Q41 54 30 13 Z",linear(44,-30,66,44,"#151915","#000506","#05090b","#1e2a29"));
    path("M32 10 Q41 52 72 40 L90 27 L79 45 L54 50 L40 40 Z",lit?"#e1d1ad":"#76827a");
    path("M25 6 Q17 -28 55 -41 Q92 -55 105 -22 Q86 -35 64 -28 L39 -14Z",lit?"#e8dbbc":"#97a396");
    path("M27 15 L43 45 L63 56 L42 99 L36 139 L25 156 L23 110 L34 65Z",linear(23,60,58,60,"#777a68","#151e1a","#020708"));
    path("M41 58 L38 89 L30 126 L28 160 L37 128 L52 72 Z",lit?"#d0c8a9":"#475651");
    path("M13 53 Q24 78 22 101 L30 122 L32 163 L20 187 L15 163Z",lit?"#9f987d":"#34433e");
    for(let i=0;i<4;i++) {
      g.save();g.translate(38-i*2,117+i*12);g.rotate(.14);
      path("M-4 0 L4 -3 L6 3 L3 11 L-4 9Z",lit?"#c6ba9f":"#747869","#283330",.6);
      g.restore();
    }
    path("M31 91 Q27 147 22 187 L13 198 L18 164 L13 135 Z",lit?"#ede1bb":"#8e9888");
    path("M3 111 L13 94 L20 133 L18 167 L11 191 L5 180 L1 143 Z","#050c0e");
    path("M8 113 L14 103 L17 140 L11 154Z","#263633");
    path("M9 172 L5 194 L14 201 L23 182 L18 194 L17 207 L4 205 L1 193Z",lit?"#d9c6a2":"#686f60");
    for(let k=0;k<13;k++){
      const u=rnd(38,100),v=-44-Math.sin((u-38)*.05)*7;
      stroke(u,v,u+rnd(-4,4),v+rnd(-14,8),"#3e392e5c",rnd(.22,.89));
    }
    glow(61,7,16,17,"#fff3c6",.49);
    disc(61,7,1.8*eye,1.9*eye,"#e0fcfa");
  });
  path("M-33 -20 Q-25 16 -32 57 L-20 115 L-16 101 L-6 119 L-2 183 L2 164 L7 109 L18 87 L28 54 L19 16 L15 -27 L-4 -52Z",linear(-23,33,26,31,"#b4b296","#eee0b8","#a5a58e","#616e60","#3d4c47"));
  path("M-20 29 L-16 92 L-2 121 L-6 77 L-11 26Z","#fff4cf55");
  path("M6 -104 L1 -92 L6 -88 L0 -76 L2 -70 L-4 -65 L-8 -47 L-14 -43 L-11 -33 L-18 -25 M-4 -65 L-23 -69 L-31 -77 M-16 -23 L-6 -13 L-7 6 L-12 20 M1 32 L-4 49 L-1 62 L-7 80 M-85 -70 L-80 -56 L-69 -50 L-72 -40",null,"#39443b9c",1.02);
  for(let i=0;i<150;i++){
    const u=rnd(-18,18),v=rnd(-27,98);
    disc(u,v,rnd(.12,.64),rnd(.12,.92),"#1c232043");
  }
  g.restore();
}
function caller(x,y,s,tilt,eye=1){
  g.save();g.translate(x,y);g.scale(s,s);
  const black="#04090b",rim="#aebcb5";
  g.lineJoin="round";
  // Tight hide follows the scapula, interrupted ribs and flexor tendons.
  both(side=>{
    const light=side<0?"#aab9b4":"#788b89";
    const hide=linear(30,170,376,287,"#171413","#584d43","#242423","#11191a","#050d12");
    const flank=path("M-3 49 L63 40 Q59 174 177 209 Q318 172 351 248 C376 308 357 363 390 462 L444 602 Q473 648 448 677 L485 947 Q498 1016 454 1003 L408 803 Q393 690 370 644 L321 514 L264 358 Q214 367 176 493 Q132 547 113 689 Q164 737 177 846 L212 1008 Q235 1096 198 1125 L276 1320 L210 1473 L241 1549 L167 1579 L137 1500 L169 1322 L92 1169 Q55 1091 88 1046 L-3 847 Z",hide,black,7);
    g.save();g.clip(flank);
    glow(211,327,157,199,"#04090c",.94);
    path("M28 51 Q63 197 151 224 Q48 200 28 51Z","#686356");
    path("M41 113 Q38 202 192 260 Q89 197 41 113Z","#95897670");
    path("M2 271 Q144 277 220 242 Q136 344 133 579 L-1 731Z","#0c1315");
    path("M0 365 Q62 530 118 519 Q80 678 107 739 L-6 780Z","#070d11");
    for(let i=0;i<7;i++){
      g.save();g.translate(0,291+i*33);g.scale(1-.052*i,1);
      path("M16 12 Q132 30 231 -41 Q218 -9 177 6 Q60 49 16 24Z",linear(12,-2,94,44,"#121719","#57534b","#242725","#05090b"));
      path("M27 14 Q115 32 212 -24 Q129 26 27 14Z",light);
      path("M78 17 Q128 16 164 1",null,"#f2eacda3",1.45);
      g.restore();
    }
    path("M95 674 Q130 722 147 823 L179 1001 Q99 805 95 674Z","#726955");
    path("M78 775 Q89 977 166 1068 L176 943 Q96 758 78 775Z","#141a1a");
    path("M101 1119 Q205 1250 196 1335 L164 1471 L161 1350Z","#2a302d");
    path("M213 1115 L266 1323 L212 1462 L238 1326Z","#817c6c");
    path("M214 199 Q331 164 353 253 C316 211 259 210 214 199Z",rim);
    path("M255 210 C402 204 345 425 432 584 Q304 380 315 324 Q327 239 255 210Z",linear(306,337,378,294,"#081012","#393936","#887e6c"));
    path("M333 294 Q363 496 426 585 Q368 495 333 294Z","#d2d8c9a1");
    path("M418 614 Q447 642 438 709 L471 942 L399 731Z","#2b2824");
    path("M417 679 Q433 747 451 930",null,"#aeb4a5",3.2);
    for(let i=0;i<3900;i++){
      const u=rnd(-5,484),v=rnd(117,1505);
      disc(u,v,rnd(.21,1.6),rnd(.43,3.5),i%3?"#050d1155":"#c7dfdb50",-.21);
    }
    for(let i=0;i<310;i++){
      const u=rnd(128,372),v=212+.002*(u-254)**2+rnd(-12,52);
      disc(u,v,rnd(.21,3.8),rnd(.6,1.94),i%6?"#aab7af70":"#ecfff9e3",.02*(u-275));
    }
    g.restore();
    path("M244 199 Q321 183 347 247 M357 283 Q366 421 421 535 M450 687 L479 917 M173 1496 L191 1543",null,light,3);
    path("M95 1118 Q80 1072 109 1026 M160 1338 L161 1390 M138 734 Q128 708 113 690",null,"#9da49699",3);
    for(let i=0;i<5;i++){
      const u=445+i*11,length=121+43*Math.sin(.86*i);
      g.save();g.translate(u,945);g.rotate(.113*(2-i));
      path("M-10 -31 Q2 -3 9 8 L12 105 L0 "+length+" L-10 "+(length+22)+" L-7 "+(length-27)+" L-4 103Z","#0b1213",black,3);
      stroke(4,37,7,96,"#a9b8aa99",2);
      if(i>0){
        path("M-4 130 Q-17 194 -23 136",null,"#adcbc7bb",1.6);
        disc(-16,164,1.7,4,"#dfebe5");
      }
      g.restore();
    }
  });
  // The unpaired sternum lies over the radial chest planes.
  path("M-24 113 L14 91 Q-7 240 51 253 L12 287 L0 471 L-17 283 L-82 229 Q-18 251 -24 113Z",linear(-35,160,26,164,"#111415","#37322d","#0e1315","#171717"));
  path("M-12 187 Q-19 245 -46 252 Q-9 240 -12 187Z","#a4a4938c");
  path("M-4 286 Q-7 326 0 405 L2 313Z","#82959866");
  skull(0,0,1,tilt,eye);
  g.restore();
}
function ridge(x,y,w,h,c,layer){
  const contour=u=>y-h*(.62+.24*Math.cos(u*.005+layer)+.14*Math.sin(u*.0121+layer*.29)+.05*Math.cos(u*.056));
  g.beginPath();g.moveTo(x,y+90);
  for(let u=x;u<=x+w+12;u+=5)g.lineTo(u,contour(u));
  g.lineTo(x+w,y+90);g.closePath();g.fillStyle=c;g.fill();
  for(let u=x;u<x+w;u+=rnd(4,12)){
    const v=contour(u),size=rnd(12,79);
    stroke(u,v+3,u,v-size,c,size*.036);
    for(let j=0;j<13;j++){
      const k=(j+1)/14,s=(j%2?1:-1)*size*k*rnd(.13,.31);
      path("M"+u+" "+(v-size+k*size*.75)+" l"+s+" "+(size*.23)+" l"+(-s)+" "+(-size*.09)+"Z",c);
    }
  }
}
function vapour(x,y,w,h){
  for(let i=0;i<19;i++)glow(rnd(x,x+w),y+rnd(-h,h),rnd(97,383),rnd(12,41),"#b7d0d6",rnd(.06,.25));
}
function title(x,y,w,h){
  g.save();
  g.shadowColor="#000d";g.shadowBlur=h*.3;g.shadowOffsetY=h*.04;
  print("LAST BUS",x,y,w,h,"#ecd7a6");
  g.restore();
  for(let i=0;i<Math.floor(w*2.7);i++) {
    const u=x+rnd(-.49,.49)*w,v=y-rnd(.01,1)*h;
    rect(u,v,rnd(1,3)*w/800,rnd(.3,1.2)*h/140,"#07151a88");
  }
}
function icon() {
  rect(0,0,W,H,linear(0,0,0,H,"#0b1820","#465f63","#90a69a","#101e22","#010509"));
  glow(460,340,641,564,"#adc8bb",.84);
  disc(473,331,254,254,linear(0,35,0,632,"#fff7cd","#bccfce","#7999a9"));
  vapour(0,170,1024,82);
  ridge(-12,695,1050,300,"#18293586",3);
  fog(0,295,W,168,"#d9dfbd",28);
  forest(0,788,W,668,"#0d262b77",26);
  branch(0,745,328,.15,25,"#041115",6);
  branch(997,696,312,-.25,31,"#051419",7);
  glow(536,508,464,510,"#040809");
  caller(510,290,1.48,-.28,1.55);
  vapour(0,710,1024,65);
  rect(0,512,W,512,linear(0,512,0,1015,"#01070800","#02090b67","#000406"));
  title(512,943,850,189);
  grain(26);
}
function coach(){
  const orange=linear(0,394,0,834,"#61350f","#946235","#bc7529","#402816","#0e1616");
  const ink="#050b0f",trim="#121716";
  const window=linear(0,361,0,650,"#212d2c","#182629","#071318","#030c10");
  path("M-60 427 L302 267 Q321 258 376 252 L730 216 Q775 217 783 254 L807 769 L314 819 L-60 766Z",ink);
  path("M-30 437 L315 279 L327 806 L-30 761Z",linear(0,460,346,532,"#0a1112","#372818","#815026"));
  for(let i=0;i<10;i++){
    const q=(Math.pow(1.12,i+1)-1)/(Math.pow(1.12,10)-1);
    const x=-36+341*q,y=493-113*q,d=17+q*31,h=129+q*117;
    path("M"+x+" "+y+" l-"+d+" "+d*.35+" v"+(h-d*.38)+" l"+d+" -3Z",linear(0,y,0,y+h,i%4===0?"#ab6b32":"#293837","#121e20","#071113"),ink,5);
    stroke(x-d,y+h*.48+4,x,y+h*.48,trim,4);
    if(i%3===0)stroke(x-11,y+8,x-11,y+h-6,"#ffce7c41",2);
  }
  for(const y of [632,658,733,755])stroke(-10,635+(y-632)*.69,327,y,ink,8);
  for(const x of [37,265]){
    disc(x,765,45,75,ink);
    disc(x-11,767,22,47,"#192124");disc(x-11,766,15,37,"#060b0e");
  }
  path("M308 333 Q308 266 344 259 L735 217 Q773 219 779 257 L798 777 L328 811Z",orange,"#25201a",6);
  path("M315 318 Q315 259 351 251 L731 210 Q758 207 774 228 Q739 222 697 230 L348 267Z","#b6ad86");
  path("M337 284 L751 242 L754 344 L341 377Z",ink,"#9c7144",4);
  g.save();g.transform(1,-.09,.025,1,352,353);
  g.shadowBlur=18;g.shadowColor="#fc8e23";print("07   LAST BUS",187,0,362,48,"#ffb751");
  for(let i=-62;i<12;i+=4)rect(0,i,389,1,"#0e141773");g.restore();
  path("M342 389 L760 356 L776 608 L345 623Z",window,ink,11);
  path("M352 395 L552 376 L556 584 L539 489 L428 415Z","#89a39618");
  path("M567 384 L751 365 L756 491 L734 456 L701 438 L663 401Z","#73918e27");
  for(let i=0;i<28;i++){
    const x=rnd(350,754),y=rnd(400,560);
    stroke(x,y,x+3,y+rnd(8,72),"#819a8d27",rnd(.4,2));
  }
  stroke(555,377,561,619,ink,12);
  for(const x of [356,579]){
    stroke(x,615,x+130,501,ink,6);stroke(x+55,567,x+168,471,ink,10);
    stroke(x+58,566,x+161,476,"#65717399",2);
  }
  path("M326 384 L242 414 L235 469 M775 348 L857 351 L860 389",null,"#090e0f",11);
  for(const [x,y] of [[212,444],[838,385]]){
    rect(x,y,44,115,ink);rect(x+7,y+7,29,93,"#273533");
    rect(x+7,y+8,4,93,"#86918a");
  }
  for(const [x,y] of [[349,270],[382,267],[686,235],[723,231]]){
    disc(x,y,10,7,"#d7682f");glow(x,y,47,30,"#ff7618",.54);
  }
  g.save();g.transform(1,-.05,.04,1,340,641);
  rect(0,0,436,112,trim);rect(9,5,417,94,"#393834");
  rect(105,4,216,115,ink);
  for(let j=0;j<10;j++)rect(113,12+j*10,199,3,"#4a4a3d");
  for(const x of [18,328]){
    rect(x,14,83,63,ink);rect(x+7,19,70,48,"#d18c3c");
    rect(x+12,25,60,35,"#ffe9a5");rect(x+23,87,42,9,"#c7611d");
  }
  rect(-29,121,493,45,ink);rect(-26,120,490,4,"#575447");
  rect(148,134,121,34,"#8b805f");print("BG • 07",209,161,91,22,"#1d211e");
  g.restore();
  for(const [x,y] of [[399,684],[711,668]]){
    g.save();g.globalCompositeOperation="screen";
    glow(x,y+165,235,216,"#ffb650",.25);
    glow(x,y,353,308,"#e57e22",.84);
    glow(x,y,152,113,"#ffc95a",.97);
    glow(x,y,287,6,"#ffbc6e",.72);
    glow(x,y,62,40,"#fffddd");
    g.restore();
  }
}
function street(){
  rect(0,0,W,H,linear(0,0,0,820,"#071118","#213943","#679397","#b1c4ae"));
  glow(1250,398,970,785,"#b3cfc5",.59);
  disc(1198,219,148,148,"#e6edcde0");
  vapour(0,119,W,111);
  ridge(0,674,W,431,"#27414d95",1);
  ridge(0,728,W,357,"#102a34b3",4);
  forest(0,699,W,454,"#132d3544",83);
  fog(0,433,W,206,"#94a99e",41);
  forest(1490,749,509,812,"#0a252a99",18,-.18);
  for(let i=0;i<5;i++){
    const s=Math.pow(.7,i),x=1782-(1-s)*775,y=734-741*s;
    stroke(x,733,x+26*s,y,"#11232a",29*s);
    stroke(x-92*s,y+61*s,x+146*s,y+40*s,"#11232a",15*s);
    for(const shift of [-62,20,99]){
      const u=x+shift*s,v=y+45*s;
      path("M"+u+" "+v+" q"+(-176*s)+" "+(228*s)+" "+(-s*229)+" "+(210*s),null,"#142328",s*4);
    }
  }
  branch(1953,738,350,-.25,70,"#04131a",6);
  branch(63,619,353,.03,68,"#021218",7);
  fog(0,659,W,111,"#d0d5b8",53);
  rect(0,708,W,H-708,linear(0,708,0,1080,"#718f8d","#253b44","#091519","#02080b"));
  path("M1034 709 L0 1036 L0 1080 L1133 715Z","#1a2825");
  path("M1242 702 L1920 778 L1920 1080 L1705 1080Z","#071415");
  path("M1187 704 L1341 1080 L1414 1080Z","#81968a4f");
  path("M1122 721 L965 846 L998 846Z M925 894 L679 1080 L757 1080 L949 893Z","#d0b16b80");
  glow(1161,774,602,242,"#b4c7b3",.37);
  for(let i=0;i<6800;i++){
    const x=rnd(0,W),y=rnd(716,H),d=(y-708)/372;
    rect(x,y,rnd(2,36)*d+1,d*rnd(.5,2.6),rnd()>.55?"#04090e66":"#bbcdba23");
  }
  glow(586,812,738,125,"#010306");
  coach();
  for(const x of [396,708]){
    glow(x,968,120,452,"#ffae45",.36);
    for(let i=0;i<1530;i++){
      const u=(rnd()+rnd()+rnd()-1.5)*108,v=rnd(840,1080);
      rect(x+u,v,rnd(3,24),rnd(.4,2.6),Math.abs(u)<26?"#ffe68a8d":"#ff932438");
    }
  }
  // Timber rails recede towards the other bank.
  for(let i=10;i>=0;i--){
    const t=1/(1+i*.45),x=1170+692*t,y=717+213*t;
    const u=1170+692/(1+(i+1)*.45),z=717+213/(1+(i+1)*.45);
    rect(x-14*t,y-143*t,25*t,141*t,"#111c22");
    for(const h of [78,133]){
      stroke(x,y-h*t,u,z-h/(1+(i+1)*.45),"#101b20",17*t);
      stroke(x,y-(h+7)*t,u,z-(h+7)/(1+(i+1)*.45),"#b5baa7",2*t);
    }
    if(i%3===0){
      rect(x-5*t,y-349*t,10*t,218*t,"#1c2123");
      rect(x-18*t,y-382*t,36*t,49*t,"#ffdb8b");
      glow(x,y-359*t,164*t,171*t,"#ffaa49",.82);
      for(let j=0;j<179;j++){
        const dy=rnd(0,251*t);
        rect(x+rnd(-46,48)*t,y+dy,rnd(1,17)*t,rnd(.3,2),"#ffb23d68");
      }
    }
  }
  glow(1323,907,261,36,"#02080b");
  path("M1260 885 L1142 1080 L1400 1080 L1397 884Z","#03090c93");
  g.save();g.translate(1320,0);g.scale(.9,1);caller(0,214,.445,.31,1.85);g.restore();
  fog(823,807,905,73,"#a8bcb1",19);
  glow(1788,1048,546,321,"#000407");
  for(let i=0;i<2400;i++){
    const x=rnd(0,W),y=rnd(0,H);
    stroke(x,y,x-5,y+rnd(12,41),i%3?"#ccf1ed19":"#97afb01a",rnd(.45,1.4));
  }
  grain(20);
}
function hand(){
  g.save();g.translate(417,643);g.rotate(-.124);g.scale(.88,.92);
  const ink="#071014";
  path("M-168 578 L-72 132 Q-68 79 -125 -19 L-122 -41 Q-75 -95 -50 -100 L31 -96 Q95 -77 107 -47 L125 31 L84 127 L88 204 L-21 600Z",linear(-127,0,117,41,"#263332","#111818","#070d11","#02080b"));
  for(const [x,y,dx,dy,w] of [[-103,-41,-135,-298,41],[-48,-92,-64,-382,48],[21,-83,40,-425,46],[88,-61,117,-354,41],[96,37,165,-154,57]]){
    g.save();g.translate(x,y);g.rotate(Math.atan2(dx,-dy));
    const h=Math.hypot(dx,dy),d=h*.54,b=h*.85;
    path("M-"+w*.51+" 45 L-"+w*.49+" -"+d+" L-"+w*.56+" -"+(d+21)+" L-"+w*.33+" -"+b+" L-"+w*.42+" -"+(b+14)+" L-"+w*.14+" -"+h+" L8 -"+(h+9)+" L"+w*.37+" -"+b+" L"+w*.42+" -"+(d+20)+" L"+w*.65+" -"+d+" L"+w*.48+" 41Z",linear(-w*.65,0,w*.65,0,"#72796a","#263633","#101719",ink));
    disc(0,-d,w*.55,w*.63,linear(-w*.59,0,w*.41,0,"#555d50","#1b2525","#04090b"));
    disc(0,29,w*.57,w*.81,"#0b1315");
    path("M-10 -"+(h-18)+" q2 -55 24 -76 l-9 69Z","#182624");
    stroke(-w*.38,-d+19,-w*.31,-20,"#9aa29060",3);
    stroke(-w*.43,-d-22,-w*.24,-b+5,"#98a69d66",3);
    g.restore();
  }
  for(const [x,y,u,v] of [[-204,-282,-107,-430],[-107,-430,56,-493],[56,-493,179,-386],[179,-386,235,-128]]){
    const drop=Math.max(y,v)+rnd(91,201);
    path("M"+x+" "+y+" Q"+((x+u)/2)+" "+drop+" "+u+" "+v,null,"#cedcd380",3);
    path("M"+(x+11)+" "+y+" Q"+((x+u)/2)+" "+(drop+28)+" "+(u-14)+" "+(v+45),null,"#c2e3df90",1.55);
    const px=(x+u)*.5,py=(y+v+2*drop)*.25;
    stroke(px,py,px+2,py+74,"#b6d5d19c",2.2);
    disc(px+2,py+74,4.1,9.2,"#d7ebe4a8");
    disc(px+1,py+71,1.3,4.2,"#e6fafc");
  }
  for(let x=-90;x<117;x+=38)stroke(x,-43,x*.44-21,138,"#62665340",6);
  g.restore();
}
function windowScene(){
  rect(0,0,W,H,linear(0,0,0,H,"#13242c","#557376","#98ad9d","#162a30","#051016"));
  forest(0,974,W,1140,"#162d3388",61);
  glow(870,415,881,742,"#a9c5b5",.83);
  fog(0,503,W,181,"#d3cec1",24);
  branch(73,829,465,.08,56,"#142930",6);
  ridge(0,787,W,435,"#19303775",5);
  caller(1259,322,2.15,.31,1.35);
  hand();
  rect(0,0,W,H,linear(0,0,0,H,"#02121944","#073d4b09","#2647501a","#09182044"));
  // Condensation, broken rivulets and two-point reflections on the glass.
  for(let j=0;j<92;j++){
    const x=rnd(0,W),y=rnd(-170,H),len=rnd(91,588);
    path("M"+x+" "+y+" q-18 72 -7 161 t3 "+len,null,"#b8d9d425",rnd(1,3.5));
  }
  for(let i=0;i<3800;i++){
    const x=rnd(0,W),y=rnd(0,H),r=Math.pow(rnd(),5)*6+.5,h=r*rnd(1,2.3);
    disc(x,y,r,h,"#07191e63");
    disc(x-r*.23,y-h*.61,r*.59,r*.3,"#d4ecec7e");
    if(r>3)disc(x+r*.28,y+h*.61,r*.36,r*.23,"#f8f7d58c");
  }
  vapour(52,792,1845,85);
  glow(1889,836,490,958,"#f69741",.32);
  glow(19,183,209,687,"#ffc370",.46);
  for(const [x,w] of [[-24,126],[705,64],[1823,137]]){
    rect(x,0,w,H,linear(x,0,x+w,0,"#000406","#0b0a09","#251f17","#090f10","#040608"));
    rect(x+4,0,3,H,"#b482546b");rect(x+w-5,0,4,H,"#805333aa");
    for(let j=0;j<120;j++){
      const u=x+rnd(0,w),v=rnd(0,H);
      stroke(u,v,u+rnd(-2,2),v+rnd(24,233),j%3?"#9077581a":"#01040a50",rnd(.2,3));
    }
  }
  rect(0,0,W,58,"#03080b");rect(0,56,W,7,"#513a26");
  rect(0,975,W,108,linear(0,975,0,1080,"#352617","#0c0e0e","#020507"));
  stroke(0,976,1920,976,"#ac7345",5);
  rect(0,679,W,401,linear(0,679,0,1080,"#01060b00","#01060956","#01060cd9"));
  title(407,999,596,139);
  grain(21);
}
