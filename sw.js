const CACHE_NAME='sajilohub-shell-v158';;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
const APP_ROOT=new URL('./',self.location).pathname;
const SDK_URL='https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2.121.0';
const APP_FILES=[APP_ROOT,APP_ROOT+'index.html',APP_ROOT+'customer.html',APP_ROOT+'manifest.webmanifest',APP_ROOT+'icons/kh-app-icon.svg',APP_ROOT+'icons/apple-touch-icon.png'];
self.addEventListener('install',event=>{
 event.waitUntil((async()=>{
  const cache=await caches.open(CACHE_NAME);
  await cache.addAll(APP_FILES);
  try{
   const request=new Request(SDK_URL,{mode:'no-cors'});
   const response=await fetch(request);
   await cache.put(request,response);
  }catch(error){console.warn('Supabase SDK cache skipped',error);}
  await self.skipWaiting();
 })());
});
self.addEventListener('activate',event=>{
 event.waitUntil((async()=>{
  const keys=await caches.keys();
  await Promise.all(keys.filter(key=>key.startsWith('sajilohub-')&&key!==CACHE_NAME).map(key=>caches.delete(key)));
  await self.clients.claim();
 })());
});
self.addEventListener('fetch',event=>{
 const request=event.request;
 if(request.method!=='GET')return;
 const url=new URL(request.url);
 if(request.url.startsWith(SDK_URL)){
  event.respondWith((async()=>{
   const cache=await caches.open(CACHE_NAME);
   const cached=await cache.match(request)||await cache.match(SDK_URL);
   if(cached)return cached;
   const response=await fetch(request);
   if(response.ok||response.type==='opaque')await cache.put(request,response.clone());
   return response;
  })());
  return;
 }
 if(url.origin===self.location.origin&&
   (url.pathname===APP_ROOT||url.pathname===APP_ROOT+'index.html')){
  event.respondWith((async()=>{
   const cache=await caches.open(CACHE_NAME);
   try{
    const response=await fetch(request);
    if(response.ok)await cache.put(request,response.clone());
    return response;
   }catch(error){
    return (await cache.match(request))||(await cache.match(APP_ROOT))||Response.error();
   }
  })());
  return;
 }
 if(url.origin===self.location.origin){
  event.respondWith(caches.match(request).then(cached=>cached||fetch(request)));
 }
});
