"use strict";
const VERSION="1.1.1";
const $=id=>document.getElementById(id);
const I18N={
en:{vps:"🖥️ VPS",tagline:"Manage your own VPN server",warnTitle:"Honest scope:",warnBody:"This panel does not provide a VPN connection or servers by itself — you need your own server/VPS. All data stays in this browser (localStorage); there is no real login here, so deploy it behind proper authentication and never publish real private keys.",dashboard:"Dashboard",servers:"Servers",clients:"Users / Clients",config:"Config & QR",activity:"Activity log",settings:"Settings",help:"Help & docs",expiringSoon:"Expiring within 7 days",quickActions:"Quick actions",addServer:"Add server",addClient:"Add user",bulkExport:"Bulk export configs",backup:"Backup (JSON)",localNote:"Everything you enter is stored only in this browser. Export a backup before clearing browser data.",searchServers:"Search servers…",name:"Name",endpoint:"Endpoint (host:port)",serverPubKey:"Server public key",dns:"DNS",subnet:"Client subnet",location:"Location / notes",statusNote:"Status / ping note (manual placeholder)",pingNote:"A static page cannot really ping your server; this field is a manual note. Real monitoring needs a backend — see docs.",save:"Save",cancel:"Cancel",searchClients:"Search users…",allStatuses:"All statuses",active:"Active",expired:"Expired",disabled:"Disabled",server:"Server",clientIp:"Client IP (inside VPN)",privKey:"Client private key",pubKey:"Client public key (for server config)",genKeys:"Generate key pair in browser",expiry:"Expiry date",trafficLimit:"Traffic limit (GB, 0 = unlimited)",trafficUsed:"Traffic used (GB, manual)",routing:"Routing mode",fullTunnel:"Full tunnel (all traffic via VPN)",splitTunnel:"Split tunnel (custom AllowedIPs)",allowedIps:"AllowedIPs (split mode)",notes:"Notes",enforceNote:"Expiry, traffic limits and disabling are records in this panel only. Enforcing them automatically needs a backend on the server — see docs.",client:"User",copy:"Copy config",downloadConf:"Download .conf",qrNote:"QR is generated locally in your browser. Scan it with the WireGuard mobile app. Never share it publicly — it contains the private key.",serverPeer:"Server-side peer block (paste into server wg0.conf)",copyPeer:"Copy peer block",clearLog:"Clear log",logNote:"Stored locally in this browser only.",panelName:"Panel name",defaultDns:"Default DNS",defaultMtu:"Default MTU",defaultPort:"Default WireGuard port",keepalive:"PersistentKeepalive (seconds)",backupRestore:"Backup / restore",exportJson:"Export JSON",importJson:"Import JSON",resetAll:"Erase all local data",backupWarn:"Backups contain private keys. Store them encrypted and never upload them publicly.",footer:"Secure VPN Panel — open source (MIT). Your data never leaves this browser.",totalUsers:"Total users",totalServers:"Servers",edit:"Edit",del:"Delete",showConfig:"Config",none:"None",copied:"Copied!",saved:"Saved",deleted:"Deleted",confirmDelete:"Delete this item?",daysLeft:"days left",expiredAgo:"expired",unlimited:"unlimited",usedOf:"used of",noServer:"Add a server first",demo:"Load demo data",printCard:"Print user card",validate:"Validate",validOk:"Config looks valid",shortcuts:"Shortcuts: 1–7 switch tabs, / focuses search, d toggles dark mode",estimator:"Data estimator",speedGuide:"Speed-test guidance"},
fa:{vps:"🖥️ VPS",tagline:"سرور VPN خودت رو مدیریت کن",warnTitle:"شفاف بگیم:",warnBody:"این پنل به‌تنهایی اتصال VPN یا سرور نمی‌ده؛ به سرور/VPS خودت نیاز داری. همه داده‌ها فقط در همین مرورگر می‌مانند (localStorage)؛ اینجا ورود واقعی وجود ندارد، پس آن را پشت احراز هویت درست بگذار و کلید خصوصی واقعی را هرگز عمومی منتشر نکن.",dashboard:"داشبورد",servers:"سرورها",clients:"کاربران",config:"کانفیگ و QR",activity:"گزارش فعالیت",settings:"تنظیمات",help:"راهنما",expiringSoon:"انقضا تا ۷ روز آینده",quickActions:"کارهای سریع",addServer:"افزودن سرور",addClient:"افزودن کاربر",bulkExport:"خروجی همه کانفیگ‌ها",backup:"پشتیبان (JSON)",localNote:"همه‌چیز فقط در همین مرورگر ذخیره می‌شود. قبل از پاک‌کردن داده مرورگر پشتیبان بگیر.",searchServers:"جستجوی سرور…",name:"نام",endpoint:"آدرس سرور (host:port)",serverPubKey:"کلید عمومی سرور",dns:"DNS",subnet:"زیرشبکه کاربران",location:"موقعیت / یادداشت",statusNote:"وضعیت / پینگ (یادداشت دستی)",pingNote:"صفحه ثابت نمی‌تواند واقعاً سرور را پینگ کند؛ این فیلد یادداشت دستی است. مانیتورینگ واقعی به بک‌اند نیاز دارد.",save:"ذخیره",cancel:"لغو",searchClients:"جستجوی کاربر…",allStatuses:"همه وضعیت‌ها",active:"فعال",expired:"منقضی",disabled:"غیرفعال",server:"سرور",clientIp:"IP کاربر داخل VPN",privKey:"کلید خصوصی کاربر",pubKey:"کلید عمومی کاربر (برای سرور)",genKeys:"ساخت جفت‌کلید در مرورگر",expiry:"تاریخ انقضا",trafficLimit:"سقف ترافیک (گیگ، ۰ = نامحدود)",trafficUsed:"ترافیک مصرف‌شده (گیگ، دستی)",routing:"حالت مسیریابی",fullTunnel:"تونل کامل (همه ترافیک از VPN)",splitTunnel:"تونل تقسیم‌شده (AllowedIPs دستی)",allowedIps:"AllowedIPs (حالت تقسیم‌شده)",notes:"یادداشت",enforceNote:"انقضا، سقف ترافیک و غیرفعال‌سازی فقط رکورد این پنل‌اند. اجرای خودکارشان به بک‌اند روی سرور نیاز دارد.",client:"کاربر",copy:"کپی کانفیگ",downloadConf:"دانلود .conf",qrNote:"QR همین‌جا در مرورگر ساخته می‌شود. با اپ WireGuard اسکن کن. هرگز عمومی منتشرش نکن — کلید خصوصی داخلش است.",serverPeer:"بخش Peer سمت سرور (در wg0.conf سرور بچسبان)",copyPeer:"کپی Peer",clearLog:"پاک‌کردن گزارش",logNote:"فقط در همین مرورگر ذخیره می‌شود.",panelName:"نام پنل",defaultDns:"DNS پیش‌فرض",defaultMtu:"MTU پیش‌فرض",defaultPort:"پورت پیش‌فرض WireGuard",keepalive:"PersistentKeepalive (ثانیه)",backupRestore:"پشتیبان / بازیابی",exportJson:"خروجی JSON",importJson:"ورود JSON",resetAll:"پاک‌کردن همه داده‌ها",backupWarn:"پشتیبان‌ها کلید خصوصی دارند. رمزنگاری‌شده نگهشان دار و هرگز عمومی آپلود نکن.",footer:"پنل VPN امن — متن‌باز (MIT). داده‌ات از این مرورگر بیرون نمی‌رود.",totalUsers:"کل کاربران",totalServers:"سرورها",edit:"ویرایش",del:"حذف",showConfig:"کانفیگ",none:"هیچ‌کدام",copied:"کپی شد!",saved:"ذخیره شد",deleted:"حذف شد",confirmDelete:"حذف شود؟",daysLeft:"روز مانده",expiredAgo:"منقضی شده",unlimited:"نامحدود",usedOf:"مصرف از",noServer:"اول یک سرور اضافه کن",demo:"بارگذاری داده نمایشی",printCard:"چاپ کارت کاربر",validate:"اعتبارسنجی",validOk:"کانفیگ درست به نظر می‌رسد",shortcuts:"میانبرها: ۱ تا ۷ تغییر تب، / جستجو، d حالت تیره",estimator:"برآورد مصرف داده",speedGuide:"راهنمای تست سرعت"},
ar:{tagline:"إدارة خادم VPN الخاص بك",warnTitle:"بصراحة:",warnBody:"هذه اللوحة لا توفر اتصال VPN أو خوادم بنفسها — تحتاج إلى خادم/VPS خاص بك. كل البيانات تبقى في هذا المتصفح؛ لا يوجد تسجيل دخول حقيقي هنا، فانشرها خلف مصادقة مناسبة ولا تنشر المفاتيح الخاصة أبداً.",dashboard:"لوحة المعلومات",servers:"الخوادم",clients:"المستخدمون",config:"الإعداد و QR",activity:"سجل النشاط",settings:"الإعدادات",help:"المساعدة",expiringSoon:"تنتهي خلال ٧ أيام",quickActions:"إجراءات سريعة",addServer:"إضافة خادم",addClient:"إضافة مستخدم",bulkExport:"تصدير كل الإعدادات",backup:"نسخة احتياطية (JSON)",localNote:"كل شيء يُحفظ في هذا المتصفح فقط. صدّر نسخة احتياطية قبل مسح بيانات المتصفح.",searchServers:"بحث الخوادم…",name:"الاسم",endpoint:"العنوان (host:port)",serverPubKey:"المفتاح العام للخادم",dns:"DNS",subnet:"الشبكة الفرعية",location:"الموقع / ملاحظات",statusNote:"الحالة / ping (ملاحظة يدوية)",pingNote:"الصفحة الثابتة لا تستطيع عمل ping حقيقي؛ هذا حقل يدوي. المراقبة الحقيقية تحتاج خادماً خلفياً.",save:"حفظ",cancel:"إلغاء",searchClients:"بحث المستخدمين…",allStatuses:"كل الحالات",active:"نشط",expired:"منتهي",disabled:"معطّل",server:"الخادم",clientIp:"IP المستخدم داخل VPN",privKey:"المفتاح الخاص للمستخدم",pubKey:"المفتاح العام للمستخدم",genKeys:"إنشاء زوج مفاتيح في المتصفح",expiry:"تاريخ الانتهاء",trafficLimit:"حد البيانات (GB، ٠ = غير محدود)",trafficUsed:"البيانات المستخدمة (GB، يدوي)",routing:"وضع التوجيه",fullTunnel:"نفق كامل",splitTunnel:"نفق مقسم (AllowedIPs يدوي)",allowedIps:"AllowedIPs",notes:"ملاحظات",enforceNote:"الانتهاء وحدود البيانات سجلات في اللوحة فقط. فرضها تلقائياً يحتاج خادماً خلفياً.",client:"المستخدم",copy:"نسخ الإعداد",downloadConf:"تنزيل .conf",qrNote:"يُنشأ QR محلياً في متصفحك. لا تشاركه علناً — يحتوي المفتاح الخاص.",serverPeer:"كتلة Peer للخادم",copyPeer:"نسخ Peer",clearLog:"مسح السجل",logNote:"يُحفظ محلياً في هذا المتصفح فقط.",panelName:"اسم اللوحة",defaultDns:"DNS الافتراضي",defaultMtu:"MTU الافتراضي",defaultPort:"منفذ WireGuard الافتراضي",keepalive:"PersistentKeepalive (ثواني)",backupRestore:"نسخ / استعادة",exportJson:"تصدير JSON",importJson:"استيراد JSON",resetAll:"مسح كل البيانات",backupWarn:"النسخ الاحتياطية تحتوي مفاتيح خاصة. احفظها مشفرة ولا ترفعها علناً.",footer:"لوحة VPN الآمنة — مفتوحة المصدر (MIT). بياناتك لا تغادر هذا المتصفح.",totalUsers:"كل المستخدمين",totalServers:"الخوادم",edit:"تعديل",del:"حذف",showConfig:"الإعداد",none:"لا شيء",copied:"تم النسخ!",saved:"تم الحفظ",deleted:"تم الحذف",confirmDelete:"حذف هذا العنصر؟",daysLeft:"يوم متبقٍ",expiredAgo:"منتهي",unlimited:"غير محدود",usedOf:"مستخدم من",noServer:"أضف خادماً أولاً",demo:"تحميل بيانات تجريبية",printCard:"طباعة بطاقة المستخدم",validate:"تحقق",validOk:"الإعداد يبدو صحيحاً",shortcuts:"اختصارات: ١–٧ للتبويبات",estimator:"تقدير البيانات",speedGuide:"دليل اختبار السرعة"},
es:{tagline:"Administra tu propio servidor VPN",dashboard:"Panel",servers:"Servidores",clients:"Usuarios",config:"Config y QR",activity:"Actividad",settings:"Ajustes",help:"Ayuda",addServer:"Añadir servidor",addClient:"Añadir usuario",save:"Guardar",cancel:"Cancelar",active:"Activo",expired:"Caducado",disabled:"Desactivado",name:"Nombre",copy:"Copiar config",downloadConf:"Descargar .conf",edit:"Editar",del:"Eliminar",totalUsers:"Usuarios totales",totalServers:"Servidores"},
de:{tagline:"Verwalte deinen eigenen VPN-Server",dashboard:"Übersicht",servers:"Server",clients:"Benutzer",config:"Config & QR",activity:"Aktivität",settings:"Einstellungen",help:"Hilfe",addServer:"Server hinzufügen",addClient:"Benutzer hinzufügen",save:"Speichern",cancel:"Abbrechen",active:"Aktiv",expired:"Abgelaufen",disabled:"Deaktiviert",name:"Name",copy:"Config kopieren",downloadConf:".conf herunterladen",edit:"Bearbeiten",del:"Löschen",totalUsers:"Benutzer gesamt",totalServers:"Server"},
ru:{tagline:"Управление своим VPN-сервером",dashboard:"Панель",servers:"Серверы",clients:"Пользователи",config:"Конфиг и QR",activity:"Журнал",settings:"Настройки",help:"Справка",addServer:"Добавить сервер",addClient:"Добавить пользователя",save:"Сохранить",cancel:"Отмена",active:"Активен",expired:"Истёк",disabled:"Отключён",name:"Имя",copy:"Копировать конфиг",downloadConf:"Скачать .conf",edit:"Изменить",del:"Удалить",totalUsers:"Всего пользователей",totalServers:"Серверы"},
tr:{vps:"🖥️ VPS",tagline:"Kendi VPN sunucunuzu yönetin",dashboard:"Panel",servers:"Sunucular",clients:"Kullanıcılar",config:"Yapılandırma ve QR",activity:"Etkinlik günlüğü",settings:"Ayarlar",help:"Yardım",addServer:"Sunucu ekle",addClient:"Kullanıcı ekle",save:"Kaydet",cancel:"İptal",active:"Aktif",expired:"Süresi doldu",disabled:"Devre dışı",name:"Ad",copy:"Yapılandırmayı kopyala",downloadConf:".conf indir",edit:"Düzenle",del:"Sil",totalUsers:"Toplam kullanıcı",totalServers:"Sunucular",searchClients:"Kullanıcı ara…",searchServers:"Sunucu ara…",expiringSoon:"7 gün içinde doluyor",quickActions:"Hızlı işlemler",bulkExport:"Tüm yapılandırmaları dışa aktar",backup:"Yedek (JSON)"},
fr:{vps:"🖥️ VPS",tagline:"Gérez votre propre serveur VPN",dashboard:"Tableau de bord",servers:"Serveurs",clients:"Utilisateurs",config:"Config et QR",activity:"Journal d'activité",settings:"Paramètres",help:"Aide",addServer:"Ajouter un serveur",addClient:"Ajouter un utilisateur",save:"Enregistrer",cancel:"Annuler",active:"Actif",expired:"Expiré",disabled:"Désactivé",name:"Nom",copy:"Copier la config",downloadConf:"Télécharger .conf",edit:"Modifier",del:"Supprimer",totalUsers:"Utilisateurs au total",totalServers:"Serveurs",searchClients:"Rechercher des utilisateurs…",searchServers:"Rechercher des serveurs…",expiringSoon:"Expire sous 7 jours",quickActions:"Actions rapides",bulkExport:"Exporter toutes les configs",backup:"Sauvegarde (JSON)"}
};
let lang=localStorage.getItem("svp-lang")||"en";
const t=k=>(I18N[lang]&&I18N[lang][k])||I18N.en[k]||k;
const uid=()=>Math.random().toString(36).slice(2,10);
let state;
function defaultState(){return{servers:[],clients:[],settings:{panelName:"Secure VPN Panel",dns:"1.1.1.1, 1.0.0.1",mtu:1420,port:51820,keepalive:25,theme:"#2563eb",logo:"🛡️"},log:[]};}
function load(){try{state=JSON.parse(localStorage.getItem("svp-state"))||defaultState();}catch(e){state=defaultState();}if(!state.settings)state=defaultState();}
function save(){localStorage.setItem("svp-state",JSON.stringify(state));}
function log(msg){state.log.unshift({at:new Date().toISOString(),msg});state.log=state.log.slice(0,200);save();}
function toast(msg){const el=$("toast");el.textContent=msg;el.classList.remove("hidden");setTimeout(()=>el.classList.add("hidden"),2200);}
function esc(s){return String(s??"").replace(/[&<>"']/g,c=>({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;","'":"&#39;"}[c]));}
function clientStatus(c){if(c.disabled)return"disabled";if(c.expiry&&new Date(c.expiry)<new Date(new Date().toDateString()))return"expired";return"active";}
function daysLeft(c){if(!c.expiry)return null;return Math.ceil((new Date(c.expiry)-new Date(new Date().toDateString()))/864e5);}
function applyLang(){document.documentElement.lang=lang;document.documentElement.dir=(lang==="fa"||lang==="ar")?"rtl":"ltr";
 document.querySelectorAll("[data-i18n]").forEach(el=>el.textContent=t(el.dataset.i18n));
 document.querySelectorAll("[data-i18n-ph]").forEach(el=>el.placeholder=t(el.dataset.i18nPh));
 $("langSelect").value=lang;$("panelTitle").textContent=state.settings.panelName||"Secure VPN Panel";document.title=state.settings.panelName||"Secure VPN Panel";document.documentElement.style.setProperty("--accent",state.settings.theme||"#2563eb");const lg=document.querySelector(".logo");if(lg)lg.textContent=state.settings.logo||"🛡️";render();}

function render(){
 const cs=state.clients,ss=state.servers;
 const counts={active:0,expired:0,disabled:0};cs.forEach(c=>counts[clientStatus(c)]++);
 $("statCards").innerHTML=[[t("totalUsers"),cs.length],[t("active"),counts.active],[t("expired"),counts.expired],[t("disabled"),counts.disabled],[t("totalServers"),ss.length]]
  .map(([l,n])=>`<div class="stat"><b>${n}</b><span>${esc(l)}</span></div>`).join("");
 const soon=cs.filter(c=>{const d=daysLeft(c);return d!==null&&d>=0&&d<=7&&!c.disabled;});
 $("expiringList").innerHTML=soon.length?soon.map(c=>`<li>${esc(c.name)} — <span class="badge soon">${daysLeft(c)} ${t("daysLeft")}</span> (${esc(c.expiry)})</li>`).join(""):`<li class="muted">${t("none")}</li>`;
 renderServers();renderClients();renderConfigOptions();renderLog();renderSettings();
}
function renderServers(){
 const q=($("serverSearch").value||"").toLowerCase();
 const list=state.servers.filter(s=>JSON.stringify(s).toLowerCase().includes(q));
 $("serverList").innerHTML=list.length?list.map(s=>`<div class="item"><h3>${esc(s.name)}</h3>
  <div class="meta" dir="ltr">${esc(s.endpoint)} · ${esc(s.subnet||"")} · DNS ${esc(s.dns||state.settings.dns)}</div>
  <div class="meta">${esc(s.location||"")} ${s.status?"· "+esc(s.status):""}</div>
  <div class="row"><button class="btn small" data-edit-server="${s.id}">${t("edit")}</button>
  <button class="btn small" data-copy-endpoint="${esc(s.endpoint)}">${t("copy")}</button>
  <button class="btn small danger" data-del-server="${s.id}">${t("del")}</button></div></div>`).join("")
  :`<p class="muted">${t("none")}</p>`;
 document.querySelectorAll("[data-edit-server]").forEach(b=>b.onclick=()=>editServer(b.dataset.editServer));
 document.querySelectorAll("[data-del-server]").forEach(b=>b.onclick=()=>{if(confirm(t("confirmDelete"))){state.servers=state.servers.filter(x=>x.id!==b.dataset.delServer);log("Server deleted");save();render();toast(t("deleted"));}});
 document.querySelectorAll("[data-copy-endpoint]").forEach(b=>b.onclick=()=>copyText(b.dataset.copyEndpoint));
 $("cfServer").innerHTML=state.servers.map(s=>`<option value="${s.id}">${esc(s.name)}</option>`).join("");
}
function renderClients(){
 const q=($("clientSearch").value||"").toLowerCase(),f=$("clientFilter").value;
 const list=state.clients.filter(c=>(f==="all"||clientStatus(c)===f)&&JSON.stringify(c).toLowerCase().includes(q));
 $("clientList").innerHTML=list.length?list.map(c=>{const st=clientStatus(c),d=daysLeft(c),srv=state.servers.find(s=>s.id===c.serverId);
  const traffic=c.trafficLimit>0?`${c.trafficUsed||0} / ${c.trafficLimit} GB`:`${c.trafficUsed||0} GB (${t("unlimited")})`;
  return `<div class="item"><h3>${esc(c.name)} <span class="badge ${st}">${t(st)}</span>${d!==null&&d>=0&&d<=7?` <span class="badge soon">${d} ${t("daysLeft")}</span>`:""}</h3>
  <div class="meta">${esc(srv?srv.name:"—")} · <span dir="ltr">${esc(c.ip||"")}</span> · ${traffic}${c.expiry?" · "+esc(c.expiry):""}${c.plan?" · "+esc(c.plan):""}${c.deviceLimit?" · ≤"+c.deviceLimit+" dev":""}</div>
  ${c.notes?`<div class="meta">${esc(c.notes)}</div>`:""}
  <div class="row wrap"><button class="btn small" data-config-client="${c.id}">${t("showConfig")}</button>
  <button class="btn small" data-edit-client="${c.id}">${t("edit")}</button>
  <button class="btn small" data-print-client="${c.id}">${t("printCard")}</button>
  <button class="btn small danger" data-del-client="${c.id}">${t("del")}</button></div></div>`;}).join("")
  :`<p class="muted">${t("none")}</p>`;
 document.querySelectorAll("[data-edit-client]").forEach(b=>b.onclick=()=>editClient(b.dataset.editClient));
 document.querySelectorAll("[data-del-client]").forEach(b=>b.onclick=()=>{if(confirm(t("confirmDelete"))){state.clients=state.clients.filter(x=>x.id!==b.dataset.delClient);log("Client deleted");save();render();toast(t("deleted"));}});
 document.querySelectorAll("[data-config-client]").forEach(b=>b.onclick=()=>{switchTab("config");$("configClient").value=b.dataset.configClient;renderConfig();});
 document.querySelectorAll("[data-print-client]").forEach(b=>b.onclick=()=>printCard(b.dataset.printClient));
}
function renderLog(){$("activityList").innerHTML=state.log.length?state.log.map(e=>`<li><span class="muted">${esc(new Date(e.at).toLocaleString())}</span> — ${esc(e.msg)}</li>`).join(""):`<li class="muted">${t("none")}</li>`;}
function renderSettings(){$("setPanelName").value=state.settings.panelName;$("setDns").value=state.settings.dns;$("setMtu").value=state.settings.mtu;$("setPort").value=state.settings.port;$("setKeepalive").value=state.settings.keepalive;if($("setTheme"))$("setTheme").value=state.settings.theme||"#2563eb";if($("setLogo"))$("setLogo").value=state.settings.logo||"🛡️";}
function buildConfig(c){
 const s=state.servers.find(x=>x.id===c.serverId)||{};
 const allowed=c.routing==="split"&&c.allowedIps?c.allowedIps:"0.0.0.0/0, ::/0";
 const presetNote=c.preset==="gaming"?"# Preset: gaming (low ping) — prefer a nearby server\n":c.preset==="night"?"# Preset: night download\n":"";const mtu=c.preset==="gaming"?1280:state.settings.mtu;return `[Interface]\n# ${c.name}${c.plan?" · plan "+c.plan:""}${c.deviceLimit?" · devices ≤ "+c.deviceLimit:""}${c.speedLimit?" · speed ≤ "+c.speedLimit+" Mbps (server-enforced)":""}\n${presetNote}PrivateKey = ${c.privKey||"REPLACE_WITH_CLIENT_PRIVATE_KEY"}\nAddress = ${c.ip||"10.8.0.2/32"}\nDNS = ${s.dns||state.settings.dns}\nMTU = ${mtu}\n\n[Peer]\nPublicKey = ${s.pubKey||"REPLACE_WITH_SERVER_PUBLIC_KEY"}\nEndpoint = ${s.endpoint||"vpn.example.com:"+state.settings.port}\nAllowedIPs = ${allowed}\nPersistentKeepalive = ${state.settings.keepalive}\n`;
}
function buildPeer(c){return `[Peer]\n# ${c.name}${c.expiry?" (expires "+c.expiry+")":""}\nPublicKey = ${c.pubKey||"REPLACE_WITH_CLIENT_PUBLIC_KEY"}\nAllowedIPs = ${(c.ip||"10.8.0.2/32").replace(/\/\d+$/,"")}/32\n`;}
function validateConfig(c){
 const errs=[];const s=state.servers.find(x=>x.id===c.serverId);
 if(!s)errs.push("No server selected");else{
  if(!/^.+:\d+$/.test(s.endpoint||""))errs.push("Endpoint must be host:port");
  if(s.pubKey&&!/^[A-Za-z0-9+/]{43}=$/.test(s.pubKey.trim()))errs.push("Server public key does not look like a WireGuard key (44-char base64)");
 }
 if(c.privKey&&!/^[A-Za-z0-9+/]{43}=$/.test(c.privKey.trim()))errs.push("Client private key does not look like a WireGuard key");
 if(c.ip&&!/^\d+\.\d+\.\d+\.\d+\/\d+$/.test(c.ip.trim()))errs.push("Client IP should look like 10.8.0.2/32");
 if(c.routing==="split"&&c.allowedIps&&!/^[\d./:, a-fA-F]+$/.test(c.allowedIps))errs.push("AllowedIPs contains unexpected characters");
 return errs;
}
function renderConfigOptions(){
 const cur=$("configClient").value;
 $("configClient").innerHTML=state.clients.map(c=>`<option value="${c.id}">${esc(c.name)}</option>`).join("");
 if(cur&&state.clients.some(c=>c.id===cur))$("configClient").value=cur;
 renderConfig();
}
function renderConfig(){
 const c=state.clients.find(x=>x.id===$("configClient").value);
 if(!c){$("configPreview").textContent=t("none");$("peerPreview").textContent="";$("qrBox").innerHTML="";return;}
 const conf=buildConfig(c);$("configPreview").textContent=conf;$("peerPreview").textContent=buildPeer(c);
 const errs=validateConfig(c);
 $("qrBox").innerHTML="";
 try{const qr=qrcode(0,"M");qr.addData(conf);qr.make();$("qrBox").innerHTML=qr.createTableTag({cellSize:4,margin:8});}
 catch(e){$("qrBox").innerHTML=`<p class="muted">QR too large / unavailable: ${esc(e.message||e)}</p>`;}
 if(errs.length)toast("⚠️ "+errs[0]);
}
function copyText(txt){navigator.clipboard?.writeText(txt).then(()=>toast(t("copied"))).catch(()=>toast(txt));}
function download(name,content,type="text/plain"){const a=document.createElement("a");a.href=URL.createObjectURL(new Blob([content],{type}));a.download=name;a.click();setTimeout(()=>URL.revokeObjectURL(a.href),2000);}
function printCard(id){const c=state.clients.find(x=>x.id===id);if(!c)return;const w=window.open("","_blank");
 w.document.write(`<title>${esc(c.name)}</title><h1>${esc(c.name)}</h1><p>Status: ${clientStatus(c)} · Expiry: ${esc(c.expiry||"-")}</p><pre>${esc(buildConfig(c))}</pre><p>Keep this private — it contains a private key.</p>`);w.document.close();w.print();}

function switchTab(name){document.querySelectorAll(".tab").forEach(b=>b.classList.toggle("active",b.dataset.tab===name));
 document.querySelectorAll(".panel-section").forEach(s=>s.classList.toggle("active",s.id==="tab-"+name));}
function editServer(id){const s=state.servers.find(x=>x.id===id);if(!s)return;switchTab("servers");
 $("sfId").value=s.id;$("sfName").value=s.name;$("sfEndpoint").value=s.endpoint;$("sfPubKey").value=s.pubKey||"";
 $("sfDns").value=s.dns||"";$("sfSubnet").value=s.subnet||"";$("sfLocation").value=s.location||"";$("sfStatus").value=s.status||"";
 $("serverForm").classList.remove("hidden");$("sfName").focus();}
function editClient(id){const c=state.clients.find(x=>x.id===id);if(!c)return;switchTab("clients");
 $("cfId").value=c.id;$("cfName").value=c.name;$("cfServer").value=c.serverId;$("cfIp").value=c.ip||"";
 $("cfPrivKey").value=c.privKey||"";$("cfPubKey").value=c.pubKey||"";$("cfExpiry").value=c.expiry||"";
 $("cfTrafficLimit").value=c.trafficLimit||0;$("cfTrafficUsed").value=c.trafficUsed||0;
 $("cfRouting").value=c.routing||"full";$("cfAllowedIps").value=c.allowedIps||"";$("cfDisabled").checked=!!c.disabled;$("cfNotes").value=c.notes||"";if($("cfPlan"))$("cfPlan").value=c.plan||"";if($("cfDiscount"))$("cfDiscount").value=c.discount||"";if($("cfDeviceLimit"))$("cfDeviceLimit").value=c.deviceLimit||0;if($("cfSpeedLimit"))$("cfSpeedLimit").value=c.speedLimit||0;if($("cfPreset"))$("cfPreset").value=c.preset||"";
 $("clientForm").classList.remove("hidden");$("cfName").focus();}
function nextIp(){const used=new Set(state.clients.map(c=>(c.ip||"").split("/")[0]));for(let i=2;i<250;i++){const ip=`10.8.0.${i}`;if(!used.has(ip))return ip+"/32";}return "10.8.0.2/32";}
async function genKeys(){
 try{
  const kp=await crypto.subtle.generateKey({name:"X25519"},true,["deriveBits"]);
  const pub=new Uint8Array(await crypto.subtle.exportKey("raw",kp.publicKey));
  const pkcs8=new Uint8Array(await crypto.subtle.exportKey("pkcs8",kp.privateKey));
  const priv=pkcs8.slice(-32);
  const b64=a=>btoa(String.fromCharCode(...a));
  $("cfPrivKey").value=b64(priv);$("cfPubKey").value=b64(pub);
  $("genKeysMsg").textContent="✓";
 }catch(e){$("genKeysMsg").textContent="X25519 not supported in this browser — generate keys with `wg genkey` on the server instead.";}
}
function bulkExport(){
 if(!state.clients.length){toast(t("none"));return;}
 const all=state.clients.map(c=>`# ===== ${c.name}.conf =====\n${buildConfig(c)}`).join("\n");
 download("all-client-configs.txt",all);log("Bulk export ("+state.clients.length+" configs)");
}
function exportJson(){download("secure-vpn-panel-backup.json",JSON.stringify(state,null,2),"application/json");log("Backup exported");}
function loadDemo(){
 const sid=uid();const soon=new Date(Date.now()+5*864e5).toISOString().slice(0,10);
 const later=new Date(Date.now()+60*864e5).toISOString().slice(0,10);
 state.servers.push({id:sid,name:"DEMO server (example only)",endpoint:"vpn.example.com:51820",pubKey:"",dns:state.settings.dns,subnet:"10.8.0.0/24",location:"Example — replace with your real server",status:"demo"});
 state.clients.push({id:uid(),name:"DEMO user — expires soon",serverId:sid,ip:nextIp(),privKey:"",pubKey:"",expiry:soon,trafficLimit:50,trafficUsed:12.5,routing:"full",allowedIps:"",disabled:false,notes:"Demo data, no real keys."});
 state.clients.push({id:uid(),name:"DEMO user — split tunnel",serverId:sid,ip:nextIp(),privKey:"",pubKey:"",expiry:later,trafficLimit:0,trafficUsed:3,routing:"split",allowedIps:"0.0.0.0/0",disabled:false,notes:"Demo data."});
 log("Demo data loaded");save();render();toast("DEMO ✓");
}
function injectExtras(){
 const dash=$("tab-dashboard");
 const card=document.createElement("div");card.className="card";
 card.innerHTML=`<h2>${t("estimator")} · IP helper</h2>
 <div class="row wrap"><label>Hours/day <input id="estHours" type="number" value="2" min="0" style="width:6rem"></label>
 <label>Mbps <input id="estMbps" type="number" value="5" min="0" style="width:6rem"></label>
 <button class="btn" id="estBtn" type="button">≈ GB/month</button><b id="estOut"></b></div>
 <div class="row wrap"><label>CIDR <input id="cidrIn" value="10.8.0.0/24" style="width:10rem"></label>
 <button class="btn" id="cidrBtn" type="button">Hosts</button><span id="cidrOut" class="muted"></span></div>
 <div class="row wrap"><button class="btn" id="demoBtn" type="button">${t("demo")}</button>
 <span class="muted">${t("shortcuts")}</span></div>
 <p class="muted">${t("speedGuide")}: test with and without VPN on the same network, prefer a nearby server, try MTU 1280–1420 if pages stall — full guide in docs/faq-troubleshooting.md.</p>`;
 dash.appendChild(card);
 $("estBtn").onclick=()=>{const gb=($("estHours").value*3600*$("estMbps").value/8/1000*30).toFixed(1);$("estOut").textContent="≈ "+gb+" GB/month";};
 $("cidrBtn").onclick=()=>{const m=$("cidrIn").value.trim().match(/^(\d+\.\d+\.\d+\.\d+)\/(\d+)$/);
   if(!m){$("cidrOut").textContent="Format: 10.8.0.0/24";return;}
   const bits=+m[2];if(bits<0||bits>32){$("cidrOut").textContent="Prefix 0–32";return;}
   $("cidrOut").textContent=(bits>=31?(bits===32?1:2):Math.pow(2,32-bits)-2)+" usable hosts";};
 $("demoBtn").onclick=loadDemo;
 const foot=document.querySelector("footer");foot.innerHTML+=` <span class="badge">v${VERSION}</span>`;
}
function init(){
 load();
 if(localStorage.getItem("svp-theme")==="dark")document.body.classList.add("dark");
 document.querySelectorAll(".tab").forEach(b=>b.onclick=()=>switchTab(b.dataset.tab));
 $("langSelect").onchange=e=>{lang=e.target.value;localStorage.setItem("svp-lang",lang);applyLang();};
 $("themeBtn").onclick=()=>{document.body.classList.toggle("dark");localStorage.setItem("svp-theme",document.body.classList.contains("dark")?"dark":"light");};
 $("serverSearch").oninput=renderServers;$("clientSearch").oninput=renderClients;$("clientFilter").onchange=renderClients;
 $("addServerBtn").onclick=$("qaAddServer").onclick=()=>{switchTab("servers");$("serverForm").reset();$("sfId").value="";$("sfDns").value=state.settings.dns;$("sfSubnet").value="10.8.0.0/24";$("serverForm").classList.remove("hidden");};
 $("addClientBtn").onclick=$("qaAddClient").onclick=()=>{if(!state.servers.length){toast(t("noServer"));return;}switchTab("clients");$("clientForm").reset();$("cfId").value="";$("cfIp").value=nextIp();$("clientForm").classList.remove("hidden");};
 $("sfCancel").onclick=()=>$("serverForm").classList.add("hidden");
 $("cfCancel").onclick=()=>$("clientForm").classList.add("hidden");
 $("serverForm").onsubmit=e=>{e.preventDefault();const id=$("sfId").value||uid();
   const s={id,name:$("sfName").value.trim(),endpoint:$("sfEndpoint").value.trim(),pubKey:$("sfPubKey").value.trim(),dns:$("sfDns").value.trim(),subnet:$("sfSubnet").value.trim(),location:$("sfLocation").value.trim(),status:$("sfStatus").value.trim()};
   const i=state.servers.findIndex(x=>x.id===id);if(i>=0)state.servers[i]=s;else state.servers.push(s);
   log("Server saved: "+s.name);save();$("serverForm").classList.add("hidden");render();toast(t("saved"));};
 $("clientForm").onsubmit=e=>{e.preventDefault();const id=$("cfId").value||uid();
   const c={id,name:$("cfName").value.trim(),serverId:$("cfServer").value,ip:$("cfIp").value.trim(),privKey:$("cfPrivKey").value.trim(),pubKey:$("cfPubKey").value.trim(),expiry:$("cfExpiry").value,trafficLimit:+$("cfTrafficLimit").value||0,trafficUsed:+$("cfTrafficUsed").value||0,routing:$("cfRouting").value,allowedIps:$("cfAllowedIps").value.trim(),disabled:$("cfDisabled").checked,notes:$("cfNotes").value.trim(),plan:$("cfPlan")?$("cfPlan").value:"",discount:$("cfDiscount")?$("cfDiscount").value.trim():"",deviceLimit:$("cfDeviceLimit")?+$("cfDeviceLimit").value||0:0,speedLimit:$("cfSpeedLimit")?+$("cfSpeedLimit").value||0:0,preset:$("cfPreset")?$("cfPreset").value:""};
   const i=state.clients.findIndex(x=>x.id===id);if(i>=0)state.clients[i]=c;else state.clients.push(c);
   log("Client saved: "+c.name);save();$("clientForm").classList.add("hidden");render();toast(t("saved"));};
 $("genKeysBtn").onclick=genKeys;
 $("configClient").onchange=renderConfig;
 $("copyConfigBtn").onclick=()=>copyText($("configPreview").textContent);
 $("copyPeerBtn").onclick=()=>copyText($("peerPreview").textContent);
 $("downloadConfigBtn").onclick=()=>{const c=state.clients.find(x=>x.id===$("configClient").value);if(c){download(c.name.replace(/[^\w-]+/g,"_")+".conf",buildConfig(c));log("Config downloaded: "+c.name);}};
 $("bulkExportBtn").onclick=$("qaBulk").onclick=bulkExport;
 $("exportBtn").onclick=$("qaBackup").onclick=exportJson;
 $("importFile").onchange=e=>{const f=e.target.files[0];if(!f)return;f.text().then(txt=>{try{const data=JSON.parse(txt);
   if(!Array.isArray(data.servers)||!Array.isArray(data.clients))throw new Error("bad format");
   state=Object.assign(defaultState(),data);log("Backup imported");save();applyLang();toast(t("saved"));}
   catch(err){toast("Import failed: "+err.message);}});};
 $("resetBtn").onclick=()=>{if(confirm(t("confirmDelete"))){state=defaultState();save();applyLang();}};
 $("clearLogBtn").onclick=()=>{state.log=[];save();renderLog();};
 $("settingsForm").onsubmit=e=>{e.preventDefault();state.settings={panelName:$("setPanelName").value.trim()||"Secure VPN Panel",dns:$("setDns").value.trim(),mtu:+$("setMtu").value||1420,port:+$("setPort").value||51820,keepalive:+$("setKeepalive").value||0,theme:$("setTheme")?$("setTheme").value:"#2563eb",logo:$("setLogo")?$("setLogo").value.trim()||"🛡️":"🛡️"};
   log("Settings saved");save();applyLang();toast(t("saved"));};
 document.addEventListener("keydown",e=>{
   if(/INPUT|TEXTAREA|SELECT/.test(document.activeElement.tagName))return;
   const tabs=["dashboard","servers","vps","clients","config","activity","settings","help"];
   if(e.key>="1"&&e.key<="8")switchTab(tabs[+e.key-1]);
   else if(e.key==="/"){e.preventDefault();switchTab("clients");$("clientSearch").focus();}
   else if(e.key.toLowerCase()==="d")$("themeBtn").click();
 });
 injectExtras();applyLang();
 if("serviceWorker" in navigator&&location.protocol.startsWith("http"))navigator.serviceWorker.register("sw.js").catch(()=>{});
}
document.addEventListener("DOMContentLoaded",init);

/* ===== v1.1.0: VPS connection + bulk/CSV/plans/subscription/global search ===== */
function vpsCfg(){try{return JSON.parse(localStorage.getItem("svp-vps"))||{};}catch(e){return{};}}
function vpsSaveCfg(c){localStorage.setItem("svp-vps",JSON.stringify(c));}
async function vpsFetch(path,opts={}){
  const {url,token}=vpsCfg();
  if(!url)throw new Error("Enter the agent URL first.");
  if(location.protocol==="https:"&&/^http:\/\//i.test(url))
    throw new Error("Mixed content blocked: this panel is HTTPS, so the agent URL must be HTTPS too (put Caddy/Nginx in front of the agent — see docs/vps-connection.md).");
  let res;
  try{
    res=await fetch(url.replace(/\/+$/,"")+path,{...opts,headers:{"Authorization":"Bearer "+(token||""),"Content-Type":"application/json",...(opts.headers||{})}});
  }catch(e){
    throw new Error("Unreachable agent. Check the URL, that the agent is running (systemctl status svp-agent), DNS/firewall, and that SVP_CORS_ORIGINS allows this panel origin ("+location.origin+").");
  }
  let data={};try{data=await res.json();}catch(e){}
  if(res.status===401)throw new Error("401 unauthorized — wrong token. Compare it with /etc/secure-vpn-panel/agent.env on the VPS.");
  if(res.status===429)throw new Error("429 rate limited — wait a minute and retry.");
  if(!res.ok)throw new Error("Agent error "+res.status+": "+(data.error||res.statusText));
  return data;
}
function fmtBytes(n){if(!n)return "0 B";const u=["B","KB","MB","GB","TB"];let i=0;while(n>=1024&&i<u.length-1){n/=1024;i++;}return n.toFixed(i?2:0)+" "+u[i];}
function renderVpsPeers(peers){
  $("vpsPeerList").innerHTML=peers&&peers.length?peers.map(p=>`<div class="item">
    <div class="meta" dir="ltr">${esc(p.public_key)}</div>
    <div class="meta">AllowedIPs ${esc(p.allowed_ips||"")} · endpoint ${esc(p.endpoint||"—")} ·
    ↓ ${fmtBytes(p.transfer_rx_bytes)} ↑ ${fmtBytes(p.transfer_tx_bytes)} ·
    handshake ${p.latest_handshake?new Date(p.latest_handshake*1000).toLocaleString():"never"}</div>
    <div class="row"><button class="btn small danger" data-vps-del="${esc(p.public_key)}">Remove from VPS</button></div></div>`).join("")
    :`<p class="muted">No peers on the VPS yet (or WireGuard unavailable there).</p>`;
  document.querySelectorAll("[data-vps-del]").forEach(b=>b.onclick=async()=>{
    if(!confirm("Remove this peer from the VPS?"))return;
    try{const r=await vpsFetch("/api/peers/"+encodeURIComponent(b.dataset.vpsDel),{method:"DELETE"});
      toast("Removed ("+r.applied+", "+r.persisted+")");log("VPS peer removed");$("vpsPeersBtn").click();}
    catch(e){$("vpsStatus").textContent="⚠️ "+e.message;}
  });
}
function initVps(){
  const cfg=vpsCfg();
  if($("vpsUrl"))$("vpsUrl").value=cfg.url||"";
  if($("vpsToken"))$("vpsToken").value=cfg.token||"";
  const fillPush=()=>{if($("vpsPushClient"))$("vpsPushClient").innerHTML=state.clients.map(c=>`<option value="${c.id}">${esc(c.name)}</option>`).join("");};
  fillPush();setInterval(fillPush,4000);
  $("vpsForm").onsubmit=async e=>{
    e.preventDefault();
    vpsSaveCfg({url:$("vpsUrl").value.trim(),token:$("vpsToken").value.trim()});
    $("vpsStatus").textContent="Testing…";
    try{
      const s=await vpsFetch("/api/status");
      const wg=s.wireguard||{};
      $("vpsStatus").textContent="✅ Connected to agent v"+s.version;
      $("vpsLive").innerHTML=`Uptime <b>${Math.floor(s.uptime_seconds/60)} min</b> · load <b>${(s.load_average||[]).map(x=>x.toFixed(2)).join(" / ")||"—"}</b><br>`+
        (wg.available?`WireGuard <b>${esc(wg.interface)}</b>: <b>${wg.peer_count}</b> peer(s)`:`⚠️ WireGuard unavailable on the VPS (is <span dir="ltr">wg</span> installed and the interface up?)`);
      renderVpsPeers(wg.peers||[]);log("VPS connection tested OK");
    }catch(err){$("vpsStatus").textContent="⚠️ "+err.message;$("vpsLive").textContent="Not connected.";}
  };
  $("vpsPeersBtn").onclick=async()=>{
    vpsSaveCfg({url:$("vpsUrl").value.trim(),token:$("vpsToken").value.trim()});
    try{const r=await vpsFetch("/api/peers");renderVpsPeers(r.peers);
      $("vpsStatus").textContent=r.wireguard_available?"✅ Peers fetched from VPS":"⚠️ Agent reachable, but WireGuard unavailable on the VPS";}
    catch(err){$("vpsStatus").textContent="⚠️ "+err.message;}
  };
  $("vpsForgetBtn").onclick=()=>{localStorage.removeItem("svp-vps");$("vpsUrl").value="";$("vpsToken").value="";
    $("vpsStatus").textContent="Token forgotten in this browser.";$("vpsLive").textContent="Not connected yet.";$("vpsPeerList").innerHTML="";};
  $("vpsPushBtn").onclick=async()=>{
    const c=state.clients.find(x=>x.id===$("vpsPushClient").value);
    if(!c){toast("Add a user first");return;}
    if(!c.pubKey){$("vpsStatus").textContent="⚠️ This user has no public key in the panel. Generate a key pair first.";return;}
    vpsSaveCfg({url:$("vpsUrl").value.trim(),token:$("vpsToken").value.trim()});
    try{
      const r=await vpsFetch("/api/peers",{method:"POST",body:JSON.stringify({public_key:c.pubKey,allowed_ips:(c.ip||"10.8.0.2/32"),name:c.name})});
      $("vpsStatus").textContent=`✅ ${c.name} pushed to VPS (applied: ${r.applied}, persisted: ${r.persisted})`;
      log("Pushed user to VPS: "+c.name);$("vpsPeersBtn").click();
    }catch(err){$("vpsStatus").textContent="⚠️ "+err.message;}
  };
}
function initExtras11(){
  // Bulk create users
  $("bulkCreateBtn").onclick=()=>{
    if(!state.servers.length){toast(t("noServer"));return;}
    const n=Math.min(200,Math.max(1,parseInt(prompt("How many users? (1-200)","10")||"0",10)||0));
    if(!n)return;
    const prefix=(prompt("Name prefix","user")||"user").trim()||"user";
    const days=parseInt(prompt("Expiry in days (0 = none)","30")||"0",10)||0;
    const expiry=days?new Date(Date.now()+days*864e5).toISOString().slice(0,10):"";
    for(let i=1;i<=n;i++)state.clients.push({id:uid(),name:`${prefix}-${i}`,serverId:state.servers[0].id,ip:nextIp(),
      privKey:"",pubKey:"",expiry,trafficLimit:0,trafficUsed:0,routing:"full",allowedIps:"",disabled:false,
      notes:"Bulk created",plan:"",discount:"",deviceLimit:0,speedLimit:0,preset:""});
    log("Bulk created "+n+" users");save();render();toast("✓ "+n);
  };
  // CSV export/import (name,server,ip,expiry,trafficLimit,plan,notes)
  $("csvExportBtn").onclick=()=>{
    const rows=[["name","server","ip","expiry","trafficLimitGB","plan","deviceLimit","notes"]];
    state.clients.forEach(c=>{const s=state.servers.find(x=>x.id===c.serverId);
      rows.push([c.name,s?s.name:"",c.ip||"",c.expiry||"",c.trafficLimit||0,c.plan||"",c.deviceLimit||0,(c.notes||"").replace(/[\r\n,]/g," ")]);});
    download("users.csv",rows.map(r=>r.map(v=>`"${String(v).replace(/"/g,'""')}"`).join(",")).join("\n"),"text/csv");
    log("Users exported to CSV");
  };
  $("csvImportFile").onchange=e=>{
    const f=e.target.files[0];if(!f)return;
    f.text().then(txt=>{
      const lines=txt.split(/\r?\n/).filter(Boolean);let added=0;
      const parse=line=>line.split(",").map(v=>v.trim().replace(/^"|"$/g,"").replace(/""/g,'"'));
      const head=parse(lines[0]||"").map(h=>h.toLowerCase());
      const idx=k=>head.indexOf(k);
      lines.slice(1).forEach(line=>{
        const v=parse(line);const name=v[idx("name")]||v[0];if(!name)return;
        const srv=state.servers.find(s=>s.name===(v[idx("server")]||""))||state.servers[0];
        if(!srv)return;
        state.clients.push({id:uid(),name,serverId:srv.id,ip:v[idx("ip")]||nextIp(),privKey:"",pubKey:"",
          expiry:v[idx("expiry")]||"",trafficLimit:+v[idx("trafficlimitgb")]||0,trafficUsed:0,routing:"full",
          allowedIps:"",disabled:false,notes:"CSV import",plan:v[idx("plan")]||"",discount:"",
          deviceLimit:+v[idx("devicelimit")]||0,speedLimit:0,preset:""});
        added++;
      });
      log("CSV import: "+added+" users");save();render();toast("✓ "+added+" imported");
    }).catch(err=>toast("CSV import failed: "+err.message));
  };
  // Subscription link text generator (local data-URI style bundle; no server hosting)
  $("subLinkBtn").onclick=()=>{
    const c=state.clients.find(x=>x.id===$("configClient").value);
    if(!c){toast(t("none"));return;}
    const bundle=state.servers.map(s=>`# ${s.name}\n${buildConfig({...c,serverId:s.id})}`).join("\n");
    const link="data:text/plain;base64,"+btoa(unescape(encodeURIComponent(bundle)));
    $("subLinkOut").textContent=link;
    copyText(link);log("Subscription link generated: "+c.name);
    toast("Subscription link copied (contains private key — share privately!)");
  };
  // All-server config bundle export
  $("bundleBtn").onclick=()=>{
    const c=state.clients.find(x=>x.id===$("configClient").value);
    if(!c){toast(t("none"));return;}
    const bundle=state.servers.map(s=>`# ===== ${c.name} @ ${s.name}.conf =====\n${buildConfig({...c,serverId:s.id})}`).join("\n");
    download(c.name.replace(/[^\w-]+/g,"_")+"-all-servers.txt",bundle);
    log("All-server bundle exported: "+c.name);
  };
  // Global search: jumps to matching user/server
  const gs=$("globalSearch");
  if(gs)gs.addEventListener("input",()=>{
    const q=gs.value.trim().toLowerCase();if(q.length<2)return;
    if(state.clients.some(c=>JSON.stringify(c).toLowerCase().includes(q))){
      switchTab("clients");$("clientSearch").value=gs.value;renderClients();
    }else if(state.servers.some(s=>JSON.stringify(s).toLowerCase().includes(q))){
      switchTab("servers");$("serverSearch").value=gs.value;renderServers();
    }
  });
  document.addEventListener("keydown",e=>{
    if((e.ctrlKey||e.metaKey)&&e.key.toLowerCase()==="k"){e.preventDefault();if(gs)gs.focus();}
    if(/INPUT|TEXTAREA|SELECT/.test(document.activeElement.tagName))return;
    if(e.key.toLowerCase()==="n"){e.preventDefault();$("addClientBtn").click();}
    if(e.key.toLowerCase()==="v"){switchTab("vps");}
  });
}
document.addEventListener("DOMContentLoaded",()=>{initVps();initExtras11();});
