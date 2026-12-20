const CACHE='hmd-v10';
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

// ===== Push Notification (ইন্তেকাল সংবাদ ইত্যাদি) =====
self.addEventListener('push',e=>{
  let d={};
  try{d=e.data.json()}catch(_){d={title:'ইন্তেকাল সংবাদ',body:e.data?e.data.text():''}}
  e.waitUntil(self.registration.showNotification(d.title||'নোটিফিকেশন',{
    body:d.body||'',icon:'/icon-192.png',badge:'/icon-192.png',
    tag:d.tag,renotify:true,data:{url:d.url||'/'}
  }));
});
self.addEventListener('notificationclick',e=>{
  e.notification.close();
  const url=(e.notification.data&&e.notification.data.url)||'/';
  e.waitUntil((async()=>{
    const cs=await clients.matchAll({type:'window',includeUncontrolled:true});
    for(const c of cs){if('focus' in c){await c.focus();c.postMessage({type:'open-url',url});return}}
    await clients.openWindow(url);
  })());
});
