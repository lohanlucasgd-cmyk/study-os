// Mude VERSION a cada atualização do app para forçar o recarregamento dos arquivos.
const VERSION="blackcat-v30";
const CORE=["./","./index.html","./config.js","./i18n.js","./manifest.webmanifest","./icons/icon-192.png","./icons/icon-512.png","./icons/apple-touch-icon.png"];
self.addEventListener("install",e=>{e.waitUntil(caches.open(VERSION).then(c=>Promise.allSettled(CORE.map(u=>c.add(u)))).then(()=>self.skipWaiting()))});
self.addEventListener("activate",e=>{e.waitUntil(caches.keys().then(k=>Promise.all(k.filter(n=>n!==VERSION).map(n=>caches.delete(n)))).then(()=>self.clients.claim()))});
self.addEventListener("fetch",e=>{
 const r=e.request;if(r.method!=="GET")return;
 const u=new URL(r.url);if(u.origin!==location.origin)return;
 // Rede primeiro: a versão nova aparece na hora; cache só entra offline.
 e.respondWith(fetch(r).then(x=>{if(x&&x.ok){const c=x.clone();caches.open(VERSION).then(k=>k.put(r,c))}return x}).catch(()=>caches.match(r,{ignoreSearch:true}).then(hit=>hit||caches.match("./index.html"))));
});
