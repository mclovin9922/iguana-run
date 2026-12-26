import {NodeIO} from '@gltf-transform/core';import {ALL_EXTENSIONS} from '@gltf-transform/extensions';
import {weld,simplify,prune,dedup,textureCompress,unpartition,flatten,join,metalRough} from '@gltf-transform/functions';
import {MeshoptSimplifier} from 'meshoptimizer';import sharp from 'sharp';import fs from 'fs';
await MeshoptSimplifier.ready;const io=new NodeIO().registerExtensions(ALL_EXTENSIONS);
const S='build/pipeline/';
const tris=d=>d.getRoot().listMeshes().flatMap(m=>m.listPrimitives()).reduce((a,p)=>a+((p.getIndices()||p.getAttribute('POSITION')).getCount()/3),0);
async function go(src,out,target,tex=1024){
  const d=await io.read(src);const t0=tris(d);const T=[metalRough(),weld()];
  if(t0>target)T.push(simplify({simplifier:MeshoptSimplifier,ratio:target/t0,error:.05}));
  T.push(prune(),textureCompress({encoder:sharp,targetFormat:'jpeg',quality:88,resize:[tex,tex],slots:/baseColor|normal|metallicRoughness|occlusion/}),unpartition());
  await d.transform(...T);await io.write(out,d);console.log(out.split('/').pop(),t0|0,'->',tris(d)|0,(fs.statSync(out).size/1e3|0)+'kB');}
const [,,k]=process.argv;
if(k=='c')for(const[a,b,t]of[['b386cd','snake',5000],['3bdfcf','shark',7000],['222b6b','eel',5000],['30203b','hawk',9999],['2405fa','lizard',9999],['dbbd4a','seal',9999]])await go(S+`obj/glb/${a}.glb`,S+`stage/${b}.glb`,t,b=='hawk'?1024:1024).catch(e=>console.log(b,e.message));
else for(const[a,t]of[['boulder_01',1600],['namaqualand_boulder_02',1600],['namaqualand_boulder_04',1800],['namaqualand_boulder_05',1400],['coast_rocks_05',2600],['dead_tree_trunk_02',1800],['dry_branches_medium_01',1500]])await go(S+`ph/${a}/${a}.gltf`,S+`stage/rocks/${a}.glb`,t).catch(e=>console.log(a,e.message));
