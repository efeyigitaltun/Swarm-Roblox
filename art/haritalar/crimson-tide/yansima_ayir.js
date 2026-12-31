// CrimsonTide.glb: KG_Yansima içindeki figürün yansımasını KG_YansimaFigur olarak ayırır. node yansima_ayir.js <giriş.glb> <çıkış.glb> <manifest.json>
const fs=require("fs");const [,,src,out,man]=process.argv;const b=fs.readFileSync(src),jl=b.readUInt32LE(12),j=JSON.parse(b.slice(20,20+jl));let bin=b.slice(28+jl);
if(j.nodes.some(n=>n.name=="KG_YansimaFigur"))throw "zaten ayrılmış";
const mi=j.nodes.find(n=>n.name=="KG_Yansima").mesh,p=j.meshes[mi].primitives[0];
const acc=i=>{const a=j.accessors[i],v=j.bufferViews[a.bufferView];return{a,o:(v.byteOffset||0)+(a.byteOffset||0),st:v.byteStride}};
const rd=(i,c)=>{const{a,o,st}=acc(i);const r=[];for(let k=0;k<a.count;k++){const t=[];for(let q=0;q<c;q++)t.push(bin.readFloatLE(o+k*(st||c*4)+q*4));r.push(t)}return r};
const P=rd(p.attributes.POSITION,3),N=rd(p.attributes.NORMAL,3),U=rd(p.attributes.TEXCOORD_0,2);const I=[];{const{a,o}=acc(p.indices);for(let k=0;k<a.count;k++)I.push(a.componentType==5123?bin.readUInt16LE(o+k*2):bin.readUInt32LE(o+k*4))}
const par=new Map(),find=x=>{while(par.get(x)!=x){par.set(x,par.get(par.get(x)));x=par.get(x)}return x},key=i=>P[i].map(x=>x.toFixed(4)).join();
const K=P.map((_,i)=>key(i));for(const k of K)par.set(k,k);for(let t=0;t<I.length;t+=3){par.set(find(K[I[t]]),find(K[I[t+1]]));par.set(find(K[I[t+1]]),find(K[I[t+2]]))}
const box=new Map();P.forEach((v,i)=>{const r=find(K[i]);let q=box.get(r);if(!q)box.set(r,q=[[1e9,1e9,1e9],[-1e9,-1e9,-1e9]]);for(let a=0;a<3;a++){q[0][a]=Math.min(q[0][a],v[a]);q[1][a]=Math.max(q[1][a],v[a])}});
const lo=[-2.45,-13.55,10.2],hi=[2.45,-4.6,12.98];const fig=new Set();for(const[r,q]of box)if([0,1,2].every(a=>q[0][a]>=lo[a]&&q[1][a]<=hi[a])){fig.add(r)}
const parts=[[],[]];for(let t=0;t<I.length;t+=3)parts[fig.has(find(K[I[t]]))?1:0].push(I[t],I[t+1],I[t+2]);
const add=(buf,target)=>{while(bin.length%4)bin=Buffer.concat([bin,Buffer.alloc(1)]);j.bufferViews.push({buffer:0,byteOffset:bin.length,byteLength:buf.length,target});bin=Buffer.concat([bin,buf]);return j.bufferViews.length-1};
const M=JSON.parse(fs.readFileSync(man));
const make=(idx,name)=>{const m=new Map(),vs=[];const ni=idx.map(i=>{if(!m.has(i)){m.set(i,vs.length);vs.push(i)}return m.get(i)});const f=(A,c)=>{const x=Buffer.alloc(vs.length*c*4);vs.forEach((v,k)=>{for(let q=0;q<c;q++)x.writeFloatLE(A[v][q],(k*c+q)*4)});return x};
 const mn=[0,1,2].map(q=>Math.min(...vs.map(v=>P[v][q]))),mx=[0,1,2].map(q=>Math.max(...vs.map(v=>P[v][q])));const ib=Buffer.alloc(ni.length*4);ni.forEach((x,k)=>ib.writeUInt32LE(x,k*4));
 const A=(o)=>j.accessors.push(o)-1;const pr={attributes:{POSITION:A({bufferView:add(f(P,3),34962),componentType:5126,count:vs.length,type:"VEC3",min:mn.map(Math.fround),max:mx.map(Math.fround)}),NORMAL:A({bufferView:add(f(N,3),34962),componentType:5126,count:vs.length,type:"VEC3"}),TEXCOORD_0:A({bufferView:add(f(U,2),34962),componentType:5126,count:vs.length,type:"VEC2"})},indices:A({bufferView:add(ib,34963),componentType:5125,count:ni.length,type:"SCALAR"})};
 const R=x=>+x.toFixed(4),e={name,tris:ni.length/3,texture:"KG_Yansima",size:mx.map((x,q)=>R(x-mn[q])),center:mx.map((x,q)=>R((x+mn[q])/2))};const at=M.findIndex(x=>x.name==name);if(at>=0)M[at]=e;else M.splice(M.findIndex(x=>x.name=="KG_Yansima")+1,0,e);console.log(JSON.stringify(e),"parça",fig.size);return pr};
j.meshes[mi].primitives=[make(parts[0],"KG_Yansima")];j.meshes.push({name:"KG_YansimaFigur",primitives:[make(parts[1],"KG_YansimaFigur")]});j.nodes.push({mesh:j.meshes.length-1,name:"KG_YansimaFigur"});j.scenes[j.scene||0].nodes.push(j.nodes.length-1);
j.buffers[0].byteLength=bin.length;let js=Buffer.from(JSON.stringify(j));js=Buffer.concat([js,Buffer.alloc((4-js.length%4)%4,32)]);const pad=Buffer.alloc((4-bin.length%4)%4);bin=Buffer.concat([bin,pad]);const H=Buffer.alloc(20);H.write("glTF",0);H.writeUInt32LE(2,4);H.writeUInt32LE(28+js.length+bin.length,8);H.writeUInt32LE(js.length,12);H.write("JSON",16);const h2=Buffer.alloc(8);h2.writeUInt32LE(bin.length,0);h2.write("BIN\0",4);
fs.writeFileSync(out,Buffer.concat([H,js,h2,bin]));fs.writeFileSync(man,JSON.stringify(M,null,1));
