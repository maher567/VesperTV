// SPDX-License-Identifier: GPL-3.0-only
// Original Maher M + play mark, derived from docs/maher-stream/maher-mark.svg.
// From repo root: node tools/maher_brand/generate.mjs
import {mkdirSync,writeFileSync} from 'node:fs';
import {dirname} from 'node:path';
function generate(){
  const palette=[[0,0,0],[8,11,20],[255,128,152],[185,162,255]];
  const be=n=>[(n>>>24)&255,(n>>>16)&255,(n>>>8)&255,n&255],le=n=>[n&255,(n>>>8)&255,(n>>>16)&255,(n>>>24)&255];
  const crc=arr=>{let c=0xffffffff;for(const b of arr){c^=b;for(let i=0;i<8;i++)c=(c>>>1)^((c&1)?0xedb88320:0)}return (c^0xffffffff)>>>0};
  const chunk=(type,data)=>{const a=[...type].map(x=>x.charCodeAt(0)).concat(data);return be(data.length).concat(a,be(crc(a)))};
  const dist=(x,y,a,b,c,d)=>{const t=Math.max(0,Math.min(1,((x-a)*(c-a)+(y-b)*(d-b))/((c-a)**2+(d-b)**2)));return Math.hypot(x-a-t*(c-a),y-b-t*(d-b))};
  function pixel(x,y,w,h){
    const s=Math.min(w,h),xx=(x+.5-(w-s)/2)*128/s,yy=(y+.5-(h-s)/2)*128/s;
    if(xx<0||xx>128||yy<0||yy>128)return 1;
    const round=Math.hypot(Math.max(0,30-xx,xx-98),Math.max(0,30-yy,yy-98));
    if(w===h&&round>30)return 0;
    if(Math.min(dist(xx,yy,24,94,24,34),dist(xx,yy,24,34,53,66),dist(xx,yy,53,66,82,34),dist(xx,yy,82,34,82,94))<=4.5)return 2;
    if(xx>=93&&xx<=118&&Math.abs(yy-64)<=16*(118-xx)/25)return 3;
    return 1;
  }
  function png(w,h){let raw=[];for(let y=0;y<h;y++){raw.push(0);for(let x=0;x<w;x+=4){let v=0;for(let j=0;j<4;j++)v=(v<<2)|(x+j<w?pixel(x+j,y,w,h):0);raw.push(v)}}
    let z=[0x78,0x01],a=1,b=0;for(const v of raw){a=(a+v)%65521;b=(b+a)%65521}for(let i=0;i<raw.length;i+=65535){const block=raw.slice(i,i+65535),n=block.length;z=z.concat([i+n===raw.length?1:0,n&255,n>>>8,(~n)&255,((~n)>>>8)&255],block)}z=z.concat(be((b<<16)|a));
    return [137,80,78,71,13,10,26,10].concat(chunk("IHDR",be(w).concat(be(h),[2,3,0,0,0])),chunk("PLTE",palette.flat()),chunk("tRNS",[0,255,255,255]),chunk("IDAT",z),chunk("IEND",[]));
  }
  function dib(n){const data=[];for(let y=n-1;y>=0;y--)for(let x=0;x<n;x++){const i=pixel(x,y,n,n),[r,g,b]=palette[i];data.push(b,g,r,i===0?0:255)}const mask=[];for(let y=n-1;y>=0;y--)for(let x=0;x<Math.ceil(n/32)*32;x+=8){let v=0;for(let j=0;j<8;j++)v=(v<<1)|(x+j<n&&pixel(x+j,y,n,n)===0?1:0);mask.push(v)}return le(40).concat(le(n),le(n*2),[1,0,32,0],le(0),le(data.length+mask.length),le(0),le(0),le(0),le(0),data,mask)}
  const sizes=[16,32,48,256],imgs=sizes.map(n=>n===256?png(n,n):dib(n));let offset=6+16*sizes.length,ico=[0,0,1,0,sizes.length,0];for(let i=0;i<sizes.length;i++){const n=sizes[i],data=imgs[i];ico=ico.concat([n%256,n%256,0,0,1,0,32,0],le(data.length),le(offset));offset+=data.length}ico=ico.concat(...imgs);
  return {"assets/icon/icon_flat.png":png(256,256),"windows/runner/resources/app_icon.ico":ico,"android/app/src/main/res/drawable-nodpi/maher_launcher.png":png(256,256),"android/app/src/main/res/drawable-nodpi/maher_banner.png":png(320,180)};
}
for(const [path,data] of Object.entries(generate())){mkdirSync(dirname(path),{recursive:true});writeFileSync(path,Buffer.from(data));}

// Replace the remaining build-source icons, web icons and remote-page icon.
function extraBrandAssets(){
  const palette=[[0,0,0],[8,11,20],[255,128,152],[185,162,255]];
  const be=n=>[(n>>>24)&255,(n>>>16)&255,(n>>>8)&255,n&255];
  const crc=arr=>{let c=0xffffffff;for(const b of arr){c^=b;for(let i=0;i<8;i++)c=(c>>>1)^((c&1)?0xedb88320:0)}return (c^0xffffffff)>>>0};
  const chunk=(type,data)=>{const a=[...type].map(x=>x.charCodeAt(0)).concat(data);return be(data.length).concat(a,be(crc(a)))};
  const dist=(x,y,a,b,c,d)=>{const t=Math.max(0,Math.min(1,((x-a)*(c-a)+(y-b)*(d-b))/((c-a)**2+(d-b)**2)));return Math.hypot(x-a-t*(c-a),y-b-t*(d-b))};
  function pixel(x,y,n,mode){
    let xx=(x+.5)*128/n, yy=(y+.5)*128/n;
    if(mode==="background")return 1;
    if(mode==="maskable"||mode==="foreground"){
      const factor=mode==="maskable"?.66:.84;
      xx=(xx-64)/factor+64; yy=(yy-64)/factor+64;
    }
    const isMark=Math.min(dist(xx,yy,24,94,24,34),dist(xx,yy,24,34,53,66),dist(xx,yy,53,66,82,34),dist(xx,yy,82,34,82,94))<=4.5;
    if(isMark)return 2;
    if(xx>=93&&xx<=118&&Math.abs(yy-64)<=16*(118-xx)/25)return 3;
    if(mode==="foreground")return 0;
    if(mode==="maskable")return 1;
    const round=Math.hypot(Math.max(0,30-xx,xx-98),Math.max(0,30-yy,yy-98));
    return round>30?0:1;
  }
  function png(n,mode){let raw=[];for(let y=0;y<n;y++){raw.push(0);for(let x=0;x<n;x+=4){let v=0;for(let j=0;j<4;j++)v=(v<<2)|(x+j<n?pixel(x+j,y,n,mode):0);raw.push(v)}}
    let z=[0x78,0x01],a=1,b=0;for(const v of raw){a=(a+v)%65521;b=(b+a)%65521}for(let i=0;i<raw.length;i+=65535){const block=raw.slice(i,i+65535),l=block.length;z=z.concat([i+l===raw.length?1:0,l&255,l>>>8,(~l)&255,((~l)>>>8)&255],block)}z=z.concat(be((b<<16)|a));
    return [137,80,78,71,13,10,26,10].concat(chunk("IHDR",be(n).concat(be(n),[2,3,0,0,0])),chunk("PLTE",palette.flat()),chunk("tRNS",[0,255,255,255]),chunk("IDAT",z),chunk("IEND",[]));
  }
  const flat512=png(512,"flat"),flat192=png(192,"flat");
  return {
    "assets/icon/icon_flat.png":flat512,
    "assets/icon/logo_source.png":flat512,
    "assets/icon/icon_background.png":png(512,"background"),
    "assets/icon/icon_foreground.png":png(512,"foreground"),
    "assets/remote/icon.png":flat192,
    "web/favicon.png":png(32,"flat"),
    "web/icons/Icon-192.png":flat192,
    "web/icons/Icon-512.png":flat512,
    "web/icons/Icon-maskable-192.png":png(192,"maskable"),
    "web/icons/Icon-maskable-512.png":png(512,"maskable")
  };
}
for(const [path,data] of Object.entries(extraBrandAssets())){mkdirSync(dirname(path),{recursive:true});writeFileSync(path,Buffer.from(data));}
// Keep the banner source independent too.
writeFileSync('assets/icon/tv_banner.png',Buffer.from(generate()['android/app/src/main/res/drawable-nodpi/maher_banner.png']));
