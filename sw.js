const CACHE='hmd-v4';
const SHELL=['/','/logo.png','/cover.jpg','/hero.jpg','/manifest.webmanifest','/icon-192.png'];
const CDN=/cdn\.jsdelivr\.net|unpkg\.com|cdnjs\.cloudflare\.com|fonts\.(googleapis|gstatic)\.com/;
self.addEventListener('install',e=>{e.waitUntil(caches.open(CACHE).then(c=>c.addAll(SHELL)).then(()=>self.skipWaiting()))});
self.addEventListener('activate',e=>{e.waitUntil(caches.keys().then(k=>Promise.all(k.filter(x=>x!==CACHE).map(x=>caches.delete(x)))).then(()=>self.clients.claim()))});
const save=(r,res)=>{if(res&&(res.ok||res.type==='opaque')){const cp=res.clone();caches.open(CACHE).then(c=>c.put(r,cp))}return res};
self.addEventListener('fetch',e=>{
  const r=e.request,u=new URL(r.url);
  if(r.method!=='GET'||(u.origin!==location.origin&&!CDN.test(r.url)))return;
  // পেজ নিজে: নেট ধীর হলে ৩ সেকেন্ড পর সংরক্ষিত কপি
  if(r.mode==='navigate'||u.pathname==='/'||u.pathname==='/index.html'){
    e.respondWith(new Promise(ok=>{
      const t=setTimeout(()=>caches.match(r).then(m=>m&&ok(m)),3000);
      fetch(r).then(res=>{clearTimeout(t);ok(save(r,res))}).catch(()=>caches.match(r).then(m=>ok(m||caches.match('/'))));
    }));
    return;
  }
  // ছবি, ফন্ট, স্ক্রিপ্ট: আগে সংরক্ষিত, পেছনে নতুন আনা
  e.respondWith(caches.match(r).then(m=>{const n=fetch(r).then(res=>save(r,res)).catch(()=>m);return m||n}));
});
