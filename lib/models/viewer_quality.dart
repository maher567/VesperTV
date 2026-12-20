// SPDX-License-Identifier: GPL-3.0-only
const preferredHeights = [0, 360, 480, 720, 1080];
const qualityPreference = 'maher.preferredHeight.v1';

// The provider owns its player, ads and adaptive streams. Only change the
// viewport and the documented PlayerJS HLS quality ceiling. No URL extraction.
String playerViewport(int height) {
  if (!preferredHeights.contains(height)) throw ArgumentError.value(height);
  return '''
(() => {
 if(window.top!==window || !['roya.tv','www.roya.tv'].includes(location.hostname) ||
    !location.pathname.startsWith('/videos/'))return -1;
 const video = document.querySelector('.pjscssed video, .aspect-video video, video');
 const stage = video?.closest('.pjscssed, .aspect-video') ||
   document.querySelector('iframe[src*="youtube.com/embed/"],iframe[src*="youtube-nocookie.com/embed/"]') ||
   video?.parentElement || document.querySelector('.relative.flex.z-50 .w-full.flex-1.relative');
 if(!stage || !document.body)return -1;
 if(!stage.hasAttribute('data-maher-player')){
  document.querySelectorAll('[data-maher-player]').forEach(e=>e.removeAttribute('data-maher-player'));
  stage.setAttribute('data-maher-player','1');
  const css=document.createElement('style');
  css.textContent='html,body{background:black!important;overflow:hidden!important}body *:not(:has([data-maher-player])):not([data-maher-player]):not([data-maher-player] *){visibility:hidden!important}[data-maher-player]{position:fixed!important;inset:0!important;width:100vw!important;height:100vh!important;max-width:none!important;max-height:none!important;background:black!important;z-index:2147483640!important}';
  if(!document.getElementById('maher-size')){
   css.id='maher-size';
   document.head.appendChild(css);
  }
  window.dispatchEvent(new Event('resize'));
 }
 if(stage.tagName==='IFRAME')return -2;
 if(video?.error)return -3;
 if(video && video.paused && !video.ended && !video.dataset.maherStarted){
  video.dataset.maherStarted='1';
  video.play().catch(()=>{});
 }
 const players=window.pljssglobal;
 if(!Array.isArray(players)||!players.length)return -2;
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

// Run independently of Flutter's polling bridge while WebView2 is loading.
String bootstrapPlayer(int height) =>
    '''
(() => {
 if(window.top!==window)return;
 const tick=()=>{
  const state=${playerViewport(height).trim()};
  if(state!==-1){
   document.title='maher-player:'+state;
   clearInterval(handle);
  }
 };
 const handle=setInterval(tick,400);
 setTimeout(()=>clearInterval(handle),45000);
})();
''';
