// Offline review lighting. Load the original glTF accessors without converting
// models through an intermediate interchange format.
(async function () {
 const T=THREE, mode=document.body.dataset.scene, house=mode==="house", face=mode==="face"
 const keep=mode==="castle"||mode==="spiral",inside=mode==="spiral"
 const list=sceneData[keep?"castle":face?"watch":mode],dance=mode==="dance"
 const renderer=new T.WebGLRenderer({antialias:true,preserveDrawingBuffer:true})
 renderer.setSize(1920,1080)
 renderer.shadowMap.enabled=true
 renderer.shadowMap.type=T.PCFSoftShadowMap
 renderer.toneMapping=T.ACESFilmicToneMapping
 renderer.toneMappingExposure=house?.97:1.03
 const scene=new T.Scene(), loader=new T.TextureLoader(), models={}, maps={}
 const xyz=(...a)=>new T.Vector3(...a)
 let seed=137
 function random(){seed=seed*16807%2147483647;return seed/2147483647}
 async function glb(name) {
  const buf=await (await fetch("../assets/models/"+name+".glb")).arrayBuffer()
  const length=new DataView(buf).getUint32(12,true)
  const gl=JSON.parse(new TextDecoder().decode(new Uint8Array(buf,20,length)))
  const g=new T.BufferGeometry()
  for(let i=0;i<4;i++){
   const a=gl.accessors[i], v=gl.bufferViews[a.bufferView],offset=28+length+v.byteOffset
   if(i===3)g.setIndex(new T.BufferAttribute(new Uint16Array(buf,offset,a.count),1))
   else g.setAttribute(["position","normal","uv"][i],new T.BufferAttribute(new Float32Array(buf,offset,v.byteLength/4),i===2?2:3))
  }
  g.center();g.computeBoundingBox()
  const s=g.boundingBox.getSize(xyz())
  g.scale(1/s.x,1/s.y,1/s.z)
  models[name]=g
 }
 async function finish(key){
  const m=maps[key]={}
  await Promise.all(["Color","Normal","Roughness"].map(async (sub,i)=>{
   const t=await loader.loadAsync("../assets/tex/"+key+sub+".png")
   if(!i)t.colorSpace=T.SRGBColorSpace
   t.flipY=false;t.wrapS=t.wrapT=T.RepeatWrapping
   t.anisotropy=4
   m[["map","normalMap","roughnessMap"][i]]=t
  }))
 }
 await Promise.all([...new Set(list.map(p=>p.mesh).filter(Boolean).concat(house||dance||keep?["Spruce1","Spruce2"]:[]))].map(glb))
 await Promise.all([...new Set(list.map(p=>p.finish).filter(Boolean).concat(["Mud"]))].map(finish))
 const sphere=new T.SphereGeometry(.5,26,20),box=new T.BoxGeometry(),cyl=new T.CylinderGeometry(.5,.5,1,32).rotateZ(Math.PI/2)
 function add(g,opts,scale,point,shadow=true) {
  const mat=new T.MeshStandardMaterial(opts)
  const obj=new T.Mesh(g,mat)
  obj.scale.set(...scale);obj.position.set(...point);obj.castShadow=shadow;obj.receiveShadow=true;scene.add(obj)
  return obj
 }
 for(const p of list){
  const {name,mesh,color,frame,size,shape,finish:key}=p
  if(name==="Gable"){
   if(frame[0]<0)continue
   const outline=new T.Shape()
   outline.moveTo(-22,12.75);outline.lineTo(22,12.75);outline.lineTo(0,20.75);outline.closePath()
   const g=new T.ExtrudeGeometry(outline,{depth:40,bevelEnabled:false})
   add(g,{color:"#"+color},[1,1,1],[0,0,-20])
   continue
  }
  const g=mesh?models[mesh]:shape==="Ball"?sphere:shape==="Cylinder"?cyl:box
  const opts={color:"#"+color,roughness:key?1:.62,...maps[key]}
  if(p.glow)Object.assign(opts,{emissive:"#"+color,emissiveIntensity:2.2})
  if(dance&&name==="Light")Object.assign(opts,{emissive:0xff220b,emissiveIntensity:3})
  if(name==="Pinpoint"||name==="Porch globe")Object.assign(opts,{emissive:name==="Pinpoint"?0xd5ffd5:0xffb056,emissiveIntensity:3})
  if(name==="11 Juniper")Object.assign(opts,{color:0x4f3426,emissive:0xff7632,emissiveIntensity:.48,transparent:true,opacity:.54})
  if(name==="Address"||name==="Fuse guide"){
   const tag=document.createElement("canvas");tag.width=1024;tag.height=192
   const ctx=tag.getContext("2d")
   ctx.fillStyle=name==="Address"?"#573728":"#172229";ctx.fillRect(0,0,1024,192)
   ctx.lineWidth=5;ctx.strokeStyle=ctx.fillStyle="#ffdfaa";ctx.strokeRect(14,14,996,164)
   ctx.textAlign="center";ctx.textBaseline="middle"
   ctx.font=name==="Address"?"bold 110px Georgia":"bold 93px Arial"
   ctx.fillText(name==="Address"?"11  JUNIPER":"FUSES   /   REAR",512,101)
   const type=new T.CanvasTexture(tag);type.colorSpace=T.SRGBColorSpace
   Object.assign(opts,{map:type,color:0xffffff,emissive:0xffce95,emissiveMap:type,emissiveIntensity:.72})
  }
  const obj=add(g,opts,size,frame.slice(0,3),name!=="11 Juniper")
  const [x,y,z,a,b,c,d,e,f,h,i,j]=frame
  obj.quaternion.setFromRotationMatrix(new T.Matrix4().set(a,b,c,0,d,e,f,0,h,i,j,0,0,0,0,1))
 }
 const ground=maps.Mud
 for(const map of Object.values(ground))map.repeat.set(60,60)
 if(keep){
  const terrain=new T.PlaneGeometry(360,360,180,180).rotateX(-Math.PI/2)
  const v=terrain.attributes.position
  for(let i=0;i<v.count;i++){
   v.setY(i,sceneData.heights[i])
  }
  terrain.computeVertexNormals()
  add(terrain,{...ground,color:0x343837,roughnessMap:null,roughness:.94},[1,1,1],[0,0,0])
 }else add(box,{...ground,color:0x303637,roughness:.9},[520,.2,520],[0,-.11,0])
 function sun(hex,power,pos,target,area){
  const light=new T.DirectionalLight(hex,power)
  light.position.set(...pos);light.target.position.set(...target);scene.add(light,light.target)
  if(area){
   light.castShadow=true
   Object.assign(light.shadow.camera,{left:-area,right:area,bottom:-area,top:area,near:.1,far:260})
   light.shadow.mapSize.set(3072,3072);light.shadow.normalBias=house?.036:.004
   light.shadow.bias=-.00009
  }
 }
 function point(hex,power,pos){
  const l=new T.PointLight(hex,power);l.position.set(...pos);scene.add(l)
 }
 const cam=new T.PerspectiveCamera(30,16/9,.1,500)
 scene.background=new T.Color(house?0x506175:0x25353a)
 scene.fog=new T.Fog(scene.background,house?49:9,house?129:40)
 scene.add(new T.HemisphereLight(0xbddaf2,0x645549,house?1.05:.6))
 if(keep){
  scene.background=new T.Color(inside?0x152024:0x61788d)
  scene.fog=new T.Fog(scene.background,inside?16:107,inside?68:277)
  cam.fov=inside?74:44
  cam.updateProjectionMatrix()
  for(const p of list)if(p.name==="Lantern")point("#"+p.color,inside?71:270,p.frame.slice(0,3))
  if(inside){
   cam.position.set(-.2,5.3,-75.7);cam.lookAt(10.7,7.1,-85)
   point(0xffc589,95,[13,10,-92])
   point(0xa6e6ff,220,[-9,16,-96])
  }else{
   for(let j=0;j<135;j++){
    const h=20+random()*37,s=j%2?1:-1
    add(models[j%3?"Spruce1":"Spruce2"],{color:0x223932},[h*.36,h,h*.36],[s*(58+random()*20),h/2,-122+random()*189])
   }
   sun(0xffebcc,2.15,[-83,93,40],[0,30,-18],90)
   sun(0xa4ccff,1.5,[44,85,-74],[0,35,0])
   cam.position.set(-31,19,127);cam.lookAt(0,32,-13)
  }
 }else if(dance){
  scene.fog.near=17;scene.fog.far=70
  for(let j=0;j<68;j++){
   const h=16+random()*27
   add(models[j%2?"Spruce1":"Spruce2"],{color:0x152726},[h*.35,h,h*.35],[random()*73-16,h/2,10+random()*41])
  }
  sun(0xcce6ff,1.37,[17,24,-19],[21,3,-2],12)
  sun(0x9ce7ff,3.2,[20,12,11],[21,3,-2])
  point(0xcceaff,88,[25,7.38,-8])
  for(const p of list)if(p.name==="Light"&&p.frame[0]>0)
   point(0xff270d,80,[p.frame[0]+.5,p.frame[1],p.frame[2]])
  cam.fov=sceneData.camera.fov;cam.updateProjectionMatrix()
  cam.position.set(...sceneData.camera.eye);cam.lookAt(...sceneData.camera.aim)
 } else if(house){
  for(let j=0;j<94;j++){
   const side=random()<.5?-1:1
   const x=side*(40+random()*78),z=random()*115-95
   const h=32+random()*47
   add(models[j%2?"Spruce1":"Spruce2"],{color:0x1a3130},[h*.38,h,h*.38],[z<-28?x*.63:x,h/2,z])
  }
  sun(0xffd6aa,1.52,[-76,52,24],[0,0,0],50)
  sun(0x9cd1ff,1.52,[28,47,-69],[0,0,0])
  point(0xff983f,107,[4.7,7,22.6])
  for(const x of [-13,13]) point(0xffa854,34,[x,5,22])
  cam.position.set(40,11.6,66);cam.lookAt(0,8.9,5)
  const litter=new T.InstancedMesh(sphere,new T.MeshStandardMaterial({roughness:.88}),5300)
  const stem=new T.Object3D()
  for(let i=0;i<5300;i++){
   const x=random()*83-31,z=18+random()*39
   const leaf=random()<.19||Math.abs(x)<4.75||Math.abs(x)<14 && z<29.5
   stem.position.set(x,leaf?.043:.22,z)
   stem.rotation.set(random()*.41,random()*6,leaf?random()*.14:random()-.5)
   stem.scale.set(leaf?.11+.19*random():.045,leaf?.044:.18+random()*.76,leaf?.28+.27*random():.081)
   stem.updateMatrix();litter.setMatrixAt(i,stem.matrix)
   litter.setColorAt(i,new T.Color(leaf?0x994719:0x3d4834).multiplyScalar(.26+random()*1.8))
  }
  scene.add(litter)
 } else {
  sun(0xffdbb5,1.59,[-10,12,-4],[0,6,0],6.5)
  sun(0x92d9ff,3.3,[5,10,4],[0,6,0])
  point(0xf9bb70,24,[-3,4,2])
  for(let j=0;j<140;j++){
   const r=.15+.64*random()
   const tree=add(cyl,{color:0x111a1a},[33,r,r],[random()*46-23,8,9+random()*39],false)
   tree.rotation.z=Math.PI/2+random()*.18-.09
  }
  for(let i=0;i<280;i++){
   const r=.009+.023*random()
   add(sphere,{color:0x9d9787,emissive:0x382c1d},[r,r,r],[random()*24-12,random()*12,random()*19],false)
  }
 }
 document.body.appendChild(renderer.domElement)
 if(face){
  cam.position.set(-2.94,8.76,-5.68);cam.lookAt(0,8.65,-1.89)
  renderer.render(scene,cam)
 } else if(mode==="hunt"){
  cam.position.set(7.41,2.39,-11.91);cam.lookAt(0,1.98,-.96)
  scene.fog.near=7;scene.fog.far=32
  renderer.render(scene,cam)
 } else if(house||dance||keep)renderer.render(scene,cam)
 else {
  renderer.setScissorTest(true)
  function pane(x,w,fov,pos,look){
   renderer.setViewport(x,0,w,1080);renderer.setScissor(x,0,w,1080)
   cam.aspect=w/1080;cam.fov=fov;cam.position.set(...pos);cam.lookAt(...look);cam.updateProjectionMatrix()
   renderer.render(scene,cam)
  }
  pane(0,1170,36,[-2.55,9.46,-8.65],[0,8.13,-.93])
  pane(1170,750,38,[6.4,5.6,-15.9],[0,5.27,-.54])
 }
 const screen=document.createElement("canvas")
 screen.width=1920;screen.height=1080
 const c=screen.getContext("2d")
 c.drawImage(renderer.domElement,0,0)
 const image=c.getImageData(0,0,1920,1080)
 const px=image.data
 for(let i=0;i<px.length;i+=4){
  const x=i/4%1920,y=Math.floor(i/7680)
  const wide=house||face||dance||keep||mode==="hunt"
  const off=wide?(x-960)/970:x<1170?(x-585)/640:(x-1545)/520
  const edge=Math.pow(.55*off**2+.45*((y-530)/553)**2,1.45)
  const fade=1-.55*edge
  const grain=(random()+random()-1)*4.1
  for(let k=0;k<3;k++)px[i+k]=px[i+k]*fade+grain
 }
 c.putImageData(image,0,0)
 if(dance){c.fillStyle="#04080b";c.fillRect(0,0,1920,113);c.fillRect(0,967,1920,113)}
 renderer.domElement.replaceWith(screen)
})().catch(e=>document.body.innerText=e.stack)
