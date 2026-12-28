// Arena props: node props.mjs <source dir> <out dir> [name...]. Run from a folder with @gltf-transform installed.
import {NodeIO} from '@gltf-transform/core';import {ALL_EXTENSIONS} from '@gltf-transform/extensions';
import {weld,simplify,prune,dedup,textureCompress,unpartition,flatten,join,metalRough} from '@gltf-transform/functions';
import {MeshoptSimplifier} from 'meshoptimizer';import sharp from 'sharp';import fs from 'fs';
await MeshoptSimplifier.ready;const io=new NodeIO().registerExtensions(ALL_EXTENSIONS);
const [,,SRC,OUT,...only]=process.argv;
const tris=d=>d.getRoot().listMeshes().flatMap(m=>m.listPrimitives()).reduce((a,p)=>a+((p.getIndices()||p.getAttribute('POSITION')).getCount()/3),0);
// name: [source, triangles, texture size, sub-folder it goes to, keep the skeleton]
const L={
 lounger:['obj/glb/974e74.glb',4900,512,'resort'],parasol:['obj/glb/6f799e.glb',9000,512,'resort'],
 planter_1:['ph/planter_box_01',6000,1024,'resort'],planter_2:['ph/planter_box_02',6000,1024,'resort'],planter_3:['ph/planter_box_03',8000,1024,'resort'],
 pot_1:['ph/potted_plant_01',30000,1024,'resort'],pot_2:['ph/potted_plant_02',26000,1024,'resort'],
 table:['ph/wooden_picnic_table',9000,1024,'resort'],chair:['ph/plastic_monobloc_chair_01',3400,512,'resort'],sprinkler:['ph/garden_sprinkler_01',8200,512,'resort'],
 cart:['ph/industrial_storage_cart',18000,1024,'resort'],trolley:['ph/tool_cart',20000,1024,'resort'],
 apple:['ph/food_apple_01',3000,512,'resort'],kiwi:['ph/food_kiwi_01',2600,512,'resort'],lime:['ph/food_lime_01',2600,512,'resort'],burger:['ph/hamburger_buns',5000,512,'resort'],cake:['ph/strawberry_chocolate_cake',9000,1024,'resort'],cake_2:['ph/carrot_cake',7000,512,'resort'],
 plate:['ph/carved_wooden_plate',2100,512,'resort'],basket:['ph/wicker_basket_01',9000,512,'resort'],
 staff:['obj/glb/bbaa56.glb',0,512,'resort',1],cat:['obj/glb/e185c3.glb',0,1024,'resort',1],
 lobster:['obj/glb/3ab14e.glb',5200,1024,'resort'],broom:['obj/glb/2661b1.glb',560,512,'resort'],
 statue:['ph/gothic_statue',14000,1024,'bones'],gate:['ph/large_iron_gate',14000,1024,'bones'],lantern:['ph/wooden_lantern_01',8000,512,'bones'],tomb:['obj/glb/61efa3.glb',7000,1024,'bones'],
 skull:['obj/glb/cf4848.glb',36000,2048,'bones'],whale:['obj/glb/5c8664.glb',60000,1024,'bones'],horse:['obj/glb/eaca50.glb',30000,1024,'bones'],
};
for(const [n,[s,t,tex,dir,skin]] of Object.entries(L)){ if(only.length&&!only.includes(n))continue;
 try{const src=s.endsWith('.glb')?`${SRC}/${s}`:`${SRC}/${s}/${s.split('/').pop()}.gltf`;const d=await io.read(src);const t0=tris(d);const T=[metalRough(),dedup()];
 if(!skin){T.push(flatten(),join(),weld());if(t0>t)T.push(simplify({simplifier:MeshoptSimplifier,ratio:t/t0,error:.02}));}
 T.push(prune(),textureCompress({encoder:sharp,targetFormat:'jpeg',quality:86,resize:[tex,tex],slots:/normal|metallicRoughness|occlusion|emissive/}));
 await d.transform(...T);
 for(const x of d.getRoot().listTextures()){const im=x.getImage();if(!im||x.getMimeType()=='image/jpeg'&&(await sharp(im).metadata()).width<=tex)continue;const st=await sharp(im).stats();
  const a=st.channels.length>3&&!st.isOpaque;const r=sharp(im).resize(tex,tex,{fit:'inside',withoutEnlargement:true});x.setImage(a?await r.png({palette:false}).toBuffer():await r.jpeg({quality:86}).toBuffer()).setMimeType(a?'image/png':'image/jpeg');if(x.getURI())x.setURI(x.getURI().replace(/\.\w+$/,a?'.png':'.jpg'));}
 await d.transform(unpartition());fs.mkdirSync(`${OUT}/${dir}`,{recursive:true});const o=`${OUT}/${dir}/${n}.glb`;await io.write(o,d);
 console.log(n,t0|0,'->',tris(d)|0,(fs.statSync(o).size/1e3|0)+'kB','mats',d.getRoot().listMaterials().map(m=>m.getName()+(m.getAlphaMode()=='OPAQUE'?'':'*')).join(','));
 }catch(e){console.log(n,'FAILED',e.message)}}
