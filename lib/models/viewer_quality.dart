// SPDX-License-Identifier: GPL-3.0-only
const preferredHeights = [0, 360, 480, 720, 1080];
const qualityPreference = 'maher.preferredHeight.v1';

// The provider owns its player, ads and adaptive streams. Only change the
// viewport and the documented PlayerJS HLS quality ceiling. No URL extraction.
String playerViewport(int height) {
  if (!preferredHeights.contains(height)) throw ArgumentError.value(height);
  return '''
(() => {
 if(location.hostname !== 'roya.tv' || !location.pathname.startsWith('/videos/'))return -1;
 const stage = document.querySelector('.relative.flex.z-50 .w-full.flex-1.relative') ||
   document.querySelector('iframe[src^="https://www.youtube.com/embed/"]');
 if(!stage)return -1;
 if(!stage.hasAttribute('data-maher-player')){
  stage.setAttribute('data-maher-player','1');
  stage.style.cssText += ';position:fixed!important;inset:0!important;width:100vw!important;height:100vh!important;max-width:none!important;max-height:none!important;background:black!important;z-index:2147483640!important;display:grid!important;align-content:center!important;';
  document.documentElement.style.overflow='hidden';
  document.body.style.overflow='hidden';
  window.dispatchEvent(new Event('resize'));
 }
 if(stage.tagName==='IFRAME')return -2;
 const players=window.pljssglobal;
 if(!Array.isArray(players)||!players.length)return stage.querySelector('video')?-2:-1;
 for(const p of players.slice().reverse()){
  try{
   if(p.api('vastnow'))return -2;
   const h=p.api('hls');
   if(!h || !h.levels || !h.levels.length || !('autoLevelCapping' in h))continue;
   const levels=h.levels.map((l,i)=>({height:l.height,i})).filter(l=>l.height>0);
   if(!levels.length)continue;
   const limit=$height;
   const allowed=levels.filter(l=>l.height<=limit);
   const target=limit===0?null:(allowed[allowed.length-1]||levels[0]);
   const cap=target?target.i:-1;
   if(h.autoLevelCapping!==cap){
    h.autoLevelCapping=cap;
    if(h.currentLevel>cap && cap>=0)h.nextLevel=cap;
   }
   return h.autoLevelCapping===cap?(target?target.height:0):-2;
  }catch(_){}
 }
 return -2;
})()
''';
}
