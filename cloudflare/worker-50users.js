// Secure VPN Panel v2.4.0 - Cloudflare Worker: 50 users, 90-day configs, VLESS default.
// Deploy from the GUI Cloudflare tab (API token, memory-only) or wrangler.
// Env: USERS_JSON = [{"name":"user1","uuid":"...","token":"...","expires":"2027-01-01","location":"Germany - Frankfurt"}]
//      WORKER_HOST = your worker hostname (auto from request if unset)
// Honest limits: Cloudflare free plan daily request limits + ToS apply.
// "Unlimited 90-day" = config validity + no traffic cap in this worker,
// NOT a guarantee Cloudflare keeps the worker or that filtering is bypassed.
function users(env){try{return JSON.parse(env.USERS_JSON||"[]")}catch(e){return[]}}
function alive(u){return u && (!u.expires || new Date(u.expires) > new Date())}
function vlessLink(host,u){
  const q=new URLSearchParams({encryption:"none",security:"tls",sni:host,type:"ws",host:host,path:"/vless/"+u.uuid});
  return "vless://"+u.uuid+"@"+host+":443?"+q.toString()+"#"+encodeURIComponent((u.location||"Cloudflare")+" "+u.name+" 90d unlimited");
}
export default { async fetch(req,env){
  const url=new URL(req.url), host=env.WORKER_HOST||url.hostname, list=users(env);
  const json=(o,s=200)=>new Response(JSON.stringify(o,null,2),{status:s,headers:{"content-type":"application/json","cache-control":"no-store"}});
  if(url.pathname==="/health") return json({ok:true,version:"2.4.0",users:list.length,alive:list.filter(alive).length,protocol:"vless"});
  let m=url.pathname.match(/^\/sub\/([A-Za-z0-9_-]+)$/);
  if(m){const u=list.find(x=>x.token===m[1]); if(!alive(u)) return json({error:"unknown or expired"},404);
    const body=btoa(vlessLink(host,u));
    return new Response(body,{headers:{"content-type":"text/plain","cache-control":"no-store","subscription-userinfo":"upload=0; download=0; total=0; expire="+Math.floor(new Date(u.expires).getTime()/1000),"profile-title":"Secure VPN Panel "+u.name}});}
  m=url.pathname.match(/^\/config\/([0-9a-fA-F-]{36})$/);
  if(m){const u=list.find(x=>x.uuid===m[1]); if(!alive(u)) return json({error:"unknown or expired"},404);
    return json({name:u.name,uuid:u.uuid,expires:u.expires,traffic:"unlimited",location:u.location||"Cloudflare",protocol:"vless",link:vlessLink(host,u)});}
  if(url.pathname==="/vless/"+ (list[0]?.uuid||"") || url.pathname.startsWith("/vless/")){
    // WebSocket upgrade endpoint placeholder: real proxying needs your origin/VPS
    // behind the worker (set ORIGIN) - a bare worker is not a VPN exit by itself.
    if(req.headers.get("Upgrade")==="websocket" && env.ORIGIN) return fetch(env.ORIGIN+url.pathname,{headers:req.headers});
    return json({error:"websocket origin not configured; set ORIGIN to your VPS Xray WS inbound"},501);
  }
  return json({service:"secure-vpn-panel-worker",version:"2.4.0",endpoints:["/health","/sub/<token>","/config/<uuid>"]});
}};
