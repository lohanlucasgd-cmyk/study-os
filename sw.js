// Mude VERSION a cada atualização do app para forçar o recarregamento dos arquivos.
const VERSION="blackcat-v46";
const CORE=["./","./index.html","./config.js","./grain.png","./i18n.js","./manifest.webmanifest","./icons/icon-192.png","./icons/icon-512.png","./icons/apple-touch-icon.png"];
self.addEventListener("install",e=>{e.waitUntil(caches.open(VERSION).then(c=>Promise.allSettled(CORE.map(u=>c.add(new Request(u,{cache:"reload"}))))).then(()=>self.skipWaiting()))});
self.addEventListener("activate",e=>{e.waitUntil(caches.keys().then(k=>Promise.all(k.filter(n=>n!==VERSION).map(n=>caches.delete(n)))).then(()=>self.clients.claim()))});
self.addEventListener("fetch",e=>{
 const r=e.request;if(r.method!=="GET")return;
 const u=new URL(r.url);if(u.origin!==location.origin)return;
 if(r.mode==="navigate"||/\/(index\.html|i18n\.js|config\.js|sw\.js)$/.test(u.pathname)){e.respondWith(fetch(r,{cache:"no-store"}).then(x=>{if(x.ok){const y=x.clone();caches.open(VERSION).then(c=>c.put("./index.html",y))}return x}).catch(()=>caches.match("./index.html",{ignoreSearch:true})));return}
 // Abre direto do cache (rápido) e baixa a versão nova em segundo plano.
 e.respondWith(caches.open(VERSION).then(async c=>{
  const hit=await c.match(r,{ignoreSearch:true});
  const net=fetch(r,{cache:"no-cache"}).then(x=>{if(x.ok)c.put(r,x.clone());return x});
  if(hit){e.waitUntil(net.catch(()=>{}));return hit}
  return net.catch(()=>c.match("./index.html"));
 }));
});
