"use strict";
const VERSION="2.3.0"; // Online VPS users: server UUID + online config + live status
const $=id=>document.getElementById(id);
const I18N={
en:{xray:"⚡ Xray",sales:"🛒 Sales",subs:"🔗 Subscription",stacks:"🧩 Stacks",tunnels:"🚇 Tunnels",vps:"🖥️ VPS",tagline:"Manage your own VPN server",warnTitle:"Honest scope:",warnBody:"This panel does not provide a VPN connection or servers by itself — you need your own server/VPS. All data stays in this browser (localStorage); there is no real login here, so deploy it behind proper authentication and never publish real private keys.",dashboard:"Dashboard",servers:"Servers",clients:"Users / Clients",config:"Config & QR",activity:"Logs & errors",settings:"Settings",help:"Help & docs",expiringSoon:"Expiring within 7 days",quickActions:"Quick actions",addServer:"Add server",addClient:"Add user",bulkExport:"Bulk export configs",backup:"Backup (JSON)",localNote:"Everything you enter is stored only in this browser. Export a backup before clearing browser data.",searchServers:"Search servers…",name:"Name",endpoint:"Endpoint (host:port)",serverPubKey:"Server public key",dns:"DNS",subnet:"Client subnet",location:"Location / notes",statusNote:"Status / ping note (manual placeholder)",pingNote:"A static page cannot really ping your server; this field is a manual note. Real monitoring needs a backend — see docs.",save:"Save",cancel:"Cancel",searchClients:"Search users…",allStatuses:"All statuses",active:"Active",expired:"Expired",disabled:"Disabled",server:"Server",clientIp:"Client IP (inside VPN)",privKey:"Client private key",pubKey:"Client public key (for server config)",genKeys:"Generate key pair in browser",expiry:"Expiry date",trafficLimit:"Traffic limit (GB, 0 = unlimited)",trafficUsed:"Traffic used (GB, manual)",routing:"Routing mode",fullTunnel:"Full tunnel (all traffic via VPN)",splitTunnel:"Split tunnel (custom AllowedIPs)",allowedIps:"AllowedIPs (split mode)",notes:"Notes",enforceNote:"Expiry, traffic limits and disabling are records in this panel only. Enforcing them automatically needs a backend on the server — see docs.",client:"User",copy:"Copy config",downloadConf:"Download .conf",qrNote:"QR is generated locally in your browser. Scan it with the WireGuard mobile app. Never share it publicly — it contains the private key.",serverPeer:"Server-side peer block (paste into server wg0.conf)",copyPeer:"Copy peer block",clearLog:"Clear log",logNote:"Stored locally in this browser only.",panelName:"Panel name",defaultDns:"Default DNS",defaultMtu:"Default MTU",defaultPort:"Default WireGuard port",keepalive:"PersistentKeepalive (seconds)",backupRestore:"Backup / restore",exportJson:"Export JSON",importJson:"Import JSON",resetAll:"Erase all local data",backupWarn:"Backups contain private keys. Store them encrypted and never upload them publicly.",footer:"Secure VPN Panel — open source (MIT). Your data never leaves this browser.",totalUsers:"Total users",totalServers:"Servers",edit:"Edit",del:"Delete",showConfig:"Config",none:"None",copied:"Copied!",saved:"Saved",deleted:"Deleted",confirmDelete:"Delete this item?",daysLeft:"days left",expiredAgo:"expired",unlimited:"unlimited",usedOf:"used of",noServer:"Add a server first",demo:"Load demo data",printCard:"Print user card",validate:"Validate",validOk:"Config looks valid",shortcuts:"Shortcuts: 1–9 tabs, s stacks, / search, d dark, l logs, b backup, ? help",estimator:"Data estimator",speedGuide:"Speed-test guidance"},
fa:{xray:"⚡ ایکس‌ری",sales:"🛒 فروش",subs:"🔗 لینک ساب",stacks:"🧩 نسخه‌ها",tunnels:"🚇 تانل‌ها",vps:"🖥️ VPS",tagline:"سرور VPN خودت رو مدیریت کن",warnTitle:"شفاف بگیم:",warnBody:"این پنل به‌تنهایی اتصال VPN یا سرور نمی‌ده؛ به سرور/VPS خودت نیاز داری. همه داده‌ها فقط در همین مرورگر می‌مانند (localStorage)؛ اینجا ورود واقعی وجود ندارد، پس آن را پشت احراز هویت درست بگذار و کلید خصوصی واقعی را هرگز عمومی منتشر نکن.",dashboard:"داشبورد",servers:"سرورها",clients:"کاربران",config:"کانفیگ و QR",activity:"لاگ و خطاها",settings:"تنظیمات",help:"راهنما",expiringSoon:"انقضا تا ۷ روز آینده",quickActions:"کارهای سریع",addServer:"افزودن سرور",addClient:"افزودن کاربر",bulkExport:"خروجی همه کانفیگ‌ها",backup:"پشتیبان (JSON)",localNote:"همه‌چیز فقط در همین مرورگر ذخیره می‌شود. قبل از پاک‌کردن داده مرورگر پشتیبان بگیر.",searchServers:"جستجوی سرور…",name:"نام",endpoint:"آدرس سرور (host:port)",serverPubKey:"کلید عمومی سرور",dns:"DNS",subnet:"زیرشبکه کاربران",location:"موقعیت / یادداشت",statusNote:"وضعیت / پینگ (یادداشت دستی)",pingNote:"صفحه ثابت نمی‌تواند واقعاً سرور را پینگ کند؛ این فیلد یادداشت دستی است. مانیتورینگ واقعی به بک‌اند نیاز دارد.",save:"ذخیره",cancel:"لغو",searchClients:"جستجوی کاربر…",allStatuses:"همه وضعیت‌ها",active:"فعال",expired:"منقضی",disabled:"غیرفعال",server:"سرور",clientIp:"IP کاربر داخل VPN",privKey:"کلید خصوصی کاربر",pubKey:"کلید عمومی کاربر (برای سرور)",genKeys:"ساخت جفت‌کلید در مرورگر",expiry:"تاریخ انقضا",trafficLimit:"سقف ترافیک (گیگ، ۰ = نامحدود)",trafficUsed:"ترافیک مصرف‌شده (گیگ، دستی)",routing:"حالت مسیریابی",fullTunnel:"تونل کامل (همه ترافیک از VPN)",splitTunnel:"تونل تقسیم‌شده (AllowedIPs دستی)",allowedIps:"AllowedIPs (حالت تقسیم‌شده)",notes:"یادداشت",enforceNote:"انقضا، سقف ترافیک و غیرفعال‌سازی فقط رکورد این پنل‌اند. اجرای خودکارشان به بک‌اند روی سرور نیاز دارد.",client:"کاربر",copy:"کپی کانفیگ",downloadConf:"دانلود .conf",qrNote:"QR همین‌جا در مرورگر ساخته می‌شود. با اپ WireGuard اسکن کن. هرگز عمومی منتشرش نکن — کلید خصوصی داخلش است.",serverPeer:"بخش Peer سمت سرور (در wg0.conf سرور بچسبان)",copyPeer:"کپی Peer",clearLog:"پاک‌کردن گزارش",logNote:"فقط در همین مرورگر ذخیره می‌شود.",panelName:"نام پنل",defaultDns:"DNS پیش‌فرض",defaultMtu:"MTU پیش‌فرض",defaultPort:"پورت پیش‌فرض WireGuard",keepalive:"PersistentKeepalive (ثانیه)",backupRestore:"پشتیبان / بازیابی",exportJson:"خروجی JSON",importJson:"ورود JSON",resetAll:"پاک‌کردن همه داده‌ها",backupWarn:"پشتیبان‌ها کلید خصوصی دارند. رمزنگاری‌شده نگهشان دار و هرگز عمومی آپلود نکن.",footer:"پنل VPN امن — متن‌باز (MIT). داده‌ات از این مرورگر بیرون نمی‌رود.",totalUsers:"کل کاربران",totalServers:"سرورها",edit:"ویرایش",del:"حذف",showConfig:"کانفیگ",none:"هیچ‌کدام",copied:"کپی شد!",saved:"ذخیره شد",deleted:"حذف شد",confirmDelete:"حذف شود؟",daysLeft:"روز مانده",expiredAgo:"منقضی شده",unlimited:"نامحدود",usedOf:"مصرف از",noServer:"اول یک سرور اضافه کن",demo:"بارگذاری داده نمایشی",printCard:"چاپ کارت کاربر",validate:"اعتبارسنجی",validOk:"کانفیگ درست به نظر می‌رسد",shortcuts:"میانبرها: ۱ تا ۸ تب‌ها، / جستجو، d تیره، l لاگ، b پشتیبان، ? راهنما",estimator:"برآورد مصرف داده",speedGuide:"راهنمای تست سرعت"},
ar:{tagline:"إدارة خادم VPN الخاص بك",warnTitle:"بصراحة:",warnBody:"هذه اللوحة لا توفر اتصال VPN أو خوادم بنفسها — تحتاج إلى خادم/VPS خاص بك. كل البيانات تبقى في هذا المتصفح؛ لا يوجد تسجيل دخول حقيقي هنا، فانشرها خلف مصادقة مناسبة ولا تنشر المفاتيح الخاصة أبداً.",dashboard:"لوحة المعلومات",servers:"الخوادم",clients:"المستخدمون",config:"الإعداد و QR",activity:"سجل النشاط",settings:"الإعدادات",help:"المساعدة",expiringSoon:"تنتهي خلال ٧ أيام",quickActions:"إجراءات سريعة",addServer:"إضافة خادم",addClient:"إضافة مستخدم",bulkExport:"تصدير كل الإعدادات",backup:"نسخة احتياطية (JSON)",localNote:"كل شيء يُحفظ في هذا المتصفح فقط. صدّر نسخة احتياطية قبل مسح بيانات المتصفح.",searchServers:"بحث الخوادم…",name:"الاسم",endpoint:"العنوان (host:port)",serverPubKey:"المفتاح العام للخادم",dns:"DNS",subnet:"الشبكة الفرعية",location:"الموقع / ملاحظات",statusNote:"الحالة / ping (ملاحظة يدوية)",pingNote:"الصفحة الثابتة لا تستطيع عمل ping حقيقي؛ هذا حقل يدوي. المراقبة الحقيقية تحتاج خادماً خلفياً.",save:"حفظ",cancel:"إلغاء",searchClients:"بحث المستخدمين…",allStatuses:"كل الحالات",active:"نشط",expired:"منتهي",disabled:"معطّل",server:"الخادم",clientIp:"IP المستخدم داخل VPN",privKey:"المفتاح الخاص للمستخدم",pubKey:"المفتاح العام للمستخدم",genKeys:"إنشاء زوج مفاتيح في المتصفح",expiry:"تاريخ الانتهاء",trafficLimit:"حد البيانات (GB، ٠ = غير محدود)",trafficUsed:"البيانات المستخدمة (GB، يدوي)",routing:"وضع التوجيه",fullTunnel:"نفق كامل",splitTunnel:"نفق مقسم (AllowedIPs يدوي)",allowedIps:"AllowedIPs",notes:"ملاحظات",enforceNote:"الانتهاء وحدود البيانات سجلات في اللوحة فقط. فرضها تلقائياً يحتاج خادماً خلفياً.",client:"المستخدم",copy:"نسخ الإعداد",downloadConf:"تنزيل .conf",qrNote:"يُنشأ QR محلياً في متصفحك. لا تشاركه علناً — يحتوي المفتاح الخاص.",serverPeer:"كتلة Peer للخادم",copyPeer:"نسخ Peer",clearLog:"مسح السجل",logNote:"يُحفظ محلياً في هذا المتصفح فقط.",panelName:"اسم اللوحة",defaultDns:"DNS الافتراضي",defaultMtu:"MTU الافتراضي",defaultPort:"منفذ WireGuard الافتراضي",keepalive:"PersistentKeepalive (ثواني)",backupRestore:"نسخ / استعادة",exportJson:"تصدير JSON",importJson:"استيراد JSON",resetAll:"مسح كل البيانات",backupWarn:"النسخ الاحتياطية تحتوي مفاتيح خاصة. احفظها مشفرة ولا ترفعها علناً.",footer:"لوحة VPN الآمنة — مفتوحة المصدر (MIT). بياناتك لا تغادر هذا المتصفح.",totalUsers:"كل المستخدمين",totalServers:"الخوادم",edit:"تعديل",del:"حذف",showConfig:"الإعداد",none:"لا شيء",copied:"تم النسخ!",saved:"تم الحفظ",deleted:"تم الحذف",confirmDelete:"حذف هذا العنصر؟",daysLeft:"يوم متبقٍ",expiredAgo:"منتهي",unlimited:"غير محدود",usedOf:"مستخدم من",noServer:"أضف خادماً أولاً",demo:"تحميل بيانات تجريبية",printCard:"طباعة بطاقة المستخدم",validate:"تحقق",validOk:"الإعداد يبدو صحيحاً",shortcuts:"اختصارات: ١–٧ للتبويبات",estimator:"تقدير البيانات",speedGuide:"دليل اختبار السرعة"},
es:{tagline:"Administra tu propio servidor VPN",dashboard:"Panel",servers:"Servidores",clients:"Usuarios",config:"Config y QR",activity:"Actividad",settings:"Ajustes",help:"Ayuda",addServer:"Añadir servidor",addClient:"Añadir usuario",save:"Guardar",cancel:"Cancelar",active:"Activo",expired:"Caducado",disabled:"Desactivado",name:"Nombre",copy:"Copiar config",downloadConf:"Descargar .conf",edit:"Editar",del:"Eliminar",totalUsers:"Usuarios totales",totalServers:"Servidores"},
de:{tagline:"Verwalte deinen eigenen VPN-Server",dashboard:"Übersicht",servers:"Server",clients:"Benutzer",config:"Config & QR",activity:"Aktivität",settings:"Einstellungen",help:"Hilfe",addServer:"Server hinzufügen",addClient:"Benutzer hinzufügen",save:"Speichern",cancel:"Abbrechen",active:"Aktiv",expired:"Abgelaufen",disabled:"Deaktiviert",name:"Name",copy:"Config kopieren",downloadConf:".conf herunterladen",edit:"Bearbeiten",del:"Löschen",totalUsers:"Benutzer gesamt",totalServers:"Server"},
ru:{tagline:"Управление своим VPN-сервером",dashboard:"Панель",servers:"Серверы",clients:"Пользователи",config:"Конфиг и QR",activity:"Журнал",settings:"Настройки",help:"Справка",addServer:"Добавить сервер",addClient:"Добавить пользователя",save:"Сохранить",cancel:"Отмена",active:"Активен",expired:"Истёк",disabled:"Отключён",name:"Имя",copy:"Копировать конфиг",downloadConf:"Скачать .conf",edit:"Изменить",del:"Удалить",totalUsers:"Всего пользователей",totalServers:"Серверы"},
tr:{vps:"🖥️ VPS",tagline:"Kendi VPN sunucunuzu yönetin",dashboard:"Panel",servers:"Sunucular",clients:"Kullanıcılar",config:"Yapılandırma ve QR",activity:"Etkinlik günlüğü",settings:"Ayarlar",help:"Yardım",addServer:"Sunucu ekle",addClient:"Kullanıcı ekle",save:"Kaydet",cancel:"İptal",active:"Aktif",expired:"Süresi doldu",disabled:"Devre dışı",name:"Ad",copy:"Yapılandırmayı kopyala",downloadConf:".conf indir",edit:"Düzenle",del:"Sil",totalUsers:"Toplam kullanıcı",totalServers:"Sunucular",searchClients:"Kullanıcı ara…",searchServers:"Sunucu ara…",expiringSoon:"7 gün içinde doluyor",quickActions:"Hızlı işlemler",bulkExport:"Tüm yapılandırmaları dışa aktar",backup:"Yedek (JSON)"},
fr:{vps:"🖥️ VPS",tagline:"Gérez votre propre serveur VPN",dashboard:"Tableau de bord",servers:"Serveurs",clients:"Utilisateurs",config:"Config et QR",activity:"Journal d'activité",settings:"Paramètres",help:"Aide",addServer:"Ajouter un serveur",addClient:"Ajouter un utilisateur",save:"Enregistrer",cancel:"Annuler",active:"Actif",expired:"Expiré",disabled:"Désactivé",name:"Nom",copy:"Copier la config",downloadConf:"Télécharger .conf",edit:"Modifier",del:"Supprimer",totalUsers:"Utilisateurs au total",totalServers:"Serveurs",searchClients:"Rechercher des utilisateurs…",searchServers:"Rechercher des serveurs…",expiringSoon:"Expire sous 7 jours",quickActions:"Actions rapides",bulkExport:"Exporter toutes les configs",backup:"Sauvegarde (JSON)"},
it:{subs:"🔗 Abbonamento",stacks:"🧩 Edizioni",tunnels:"🚇 Tunnel",vps:"🖥️ VPS",tagline:"Gestisci il tuo server VPN",dashboard:"Dashboard",servers:"Server",clients:"Utenti",config:"Config e QR",activity:"Log ed errori",settings:"Impostazioni",help:"Aiuto",addServer:"Aggiungi server",addClient:"Aggiungi utente",save:"Salva",cancel:"Annulla",active:"Attivo",expired:"Scaduto",disabled:"Disabilitato",name:"Nome",copy:"Copia config",downloadConf:"Scarica .conf",edit:"Modifica",del:"Elimina",totalUsers:"Utenti totali",totalServers:"Server",searchClients:"Cerca utenti…",searchServers:"Cerca server…",expiringSoon:"Scade entro 7 giorni",quickActions:"Azioni rapide",bulkExport:"Esporta tutte le config",backup:"Backup (JSON)",client:"Utente",none:"Nessuno",copied:"Copiato!",saved:"Salvato",deleted:"Eliminato"},
pt:{subs:"🔗 Assinatura",stacks:"🧩 Edições",tunnels:"🚇 Túneis",vps:"🖥️ VPS",tagline:"Gerencie seu servidor VPN",dashboard:"Painel",servers:"Servidores",clients:"Usuários",config:"Config e QR",activity:"Logs e erros",settings:"Configurações",help:"Ajuda",addServer:"Adicionar servidor",addClient:"Adicionar usuário",save:"Salvar",cancel:"Cancelar",active:"Ativo",expired:"Expirado",disabled:"Desativado",name:"Nome",copy:"Copiar config",downloadConf:"Baixar .conf",edit:"Editar",del:"Excluir",totalUsers:"Total de usuários",totalServers:"Servidores",searchClients:"Buscar usuários…",searchServers:"Buscar servidores…",expiringSoon:"Expira em 7 dias",quickActions:"Ações rápidas",bulkExport:"Exportar todas as configs",backup:"Backup (JSON)",client:"Usuário",none:"Nenhum",copied:"Copiado!",saved:"Salvo",deleted:"Excluído"},
nl:{subs:"🔗 Abonnement",stacks:"🧩 Edities",tunnels:"🚇 Tunnels",vps:"🖥️ VPS",tagline:"Beheer je eigen VPN-server",dashboard:"Dashboard",servers:"Servers",clients:"Gebruikers",config:"Config & QR",activity:"Logs & fouten",settings:"Instellingen",help:"Help",addServer:"Server toevoegen",addClient:"Gebruiker toevoegen",save:"Opslaan",cancel:"Annuleren",active:"Actief",expired:"Verlopen",disabled:"Uitgeschakeld",name:"Naam",copy:"Config kopiëren",downloadConf:".conf downloaden",edit:"Bewerken",del:"Verwijderen",totalUsers:"Totaal gebruikers",totalServers:"Servers",searchClients:"Gebruikers zoeken…",searchServers:"Servers zoeken…",expiringSoon:"Verloopt binnen 7 dagen",quickActions:"Snelle acties",bulkExport:"Alle configs exporteren",backup:"Back-up (JSON)",client:"Gebruiker",none:"Geen",copied:"Gekopieerd!",saved:"Opgeslagen",deleted:"Verwijderd"},
pl:{subs:"🔗 Subskrypcja",stacks:"🧩 Wydania",tunnels:"🚇 Tunele",vps:"🖥️ VPS",tagline:"Zarządzaj własnym serwerem VPN",dashboard:"Panel",servers:"Serwery",clients:"Użytkownicy",config:"Konfiguracja i QR",activity:"Logi i błędy",settings:"Ustawienia",help:"Pomoc",addServer:"Dodaj serwer",addClient:"Dodaj użytkownika",save:"Zapisz",cancel:"Anuluj",active:"Aktywny",expired:"Wygasł",disabled:"Wyłączony",name:"Nazwa",copy:"Kopiuj konfigurację",downloadConf:"Pobierz .conf",edit:"Edytuj",del:"Usuń",totalUsers:"Użytkowników łącznie",totalServers:"Serwery",searchClients:"Szukaj użytkowników…",searchServers:"Szukaj serwerów…",expiringSoon:"Wygasa w 7 dni",quickActions:"Szybkie akcje",bulkExport:"Eksportuj wszystkie konfiguracje",backup:"Kopia zapasowa (JSON)",client:"Użytkownik",none:"Brak",copied:"Skopiowano!",saved:"Zapisano",deleted:"Usunięto"},
uk:{subs:"🔗 Підписка",stacks:"🧩 Видання",tunnels:"🚇 Тунелі",vps:"🖥️ VPS",tagline:"Керуйте власним VPN-сервером",dashboard:"Панель",servers:"Сервери",clients:"Користувачі",config:"Конфіг і QR",activity:"Логи та помилки",settings:"Налаштування",help:"Допомога",addServer:"Додати сервер",addClient:"Додати користувача",save:"Зберегти",cancel:"Скасувати",active:"Активний",expired:"Закінчився",disabled:"Вимкнено",name:"Назва",copy:"Копіювати конфіг",downloadConf:"Завантажити .conf",edit:"Редагувати",del:"Видалити",totalUsers:"Усього користувачів",totalServers:"Сервери",searchClients:"Пошук користувачів…",searchServers:"Пошук серверів…",expiringSoon:"Закінчується за 7 днів",quickActions:"Швидкі дії",bulkExport:"Експорт усіх конфігів",backup:"Резервна копія (JSON)",client:"Користувач",none:"Немає",copied:"Скопійовано!",saved:"Збережено",deleted:"Видалено"},
ja:{subs:"🔗 サブスクリプション",stacks:"🧩 エディション",tunnels:"🚇 トンネル",vps:"🖥️ VPS",tagline:"自分のVPNサーバーを管理",dashboard:"ダッシュボード",servers:"サーバー",clients:"ユーザー",config:"設定とQR",activity:"ログとエラー",settings:"設定",help:"ヘルプ",addServer:"サーバー追加",addClient:"ユーザー追加",save:"保存",cancel:"キャンセル",active:"有効",expired:"期限切れ",disabled:"無効",name:"名前",copy:"設定をコピー",downloadConf:".confをダウンロード",edit:"編集",del:"削除",totalUsers:"ユーザー総数",totalServers:"サーバー",searchClients:"ユーザーを検索…",searchServers:"サーバーを検索…",expiringSoon:"7日以内に期限切れ",quickActions:"クイックアクション",bulkExport:"全設定をエクスポート",backup:"バックアップ (JSON)",client:"ユーザー",none:"なし",copied:"コピーしました",saved:"保存しました",deleted:"削除しました"},
ko:{subs:"🔗 구독",stacks:"🧩 에디션",tunnels:"🚇 터널",vps:"🖥️ VPS",tagline:"내 VPN 서버 관리",dashboard:"대시보드",servers:"서버",clients:"사용자",config:"설정 및 QR",activity:"로그 및 오류",settings:"설정",help:"도움말",addServer:"서버 추가",addClient:"사용자 추가",save:"저장",cancel:"취소",active:"활성",expired:"만료됨",disabled:"비활성",name:"이름",copy:"설정 복사",downloadConf:".conf 다운로드",edit:"편집",del:"삭제",totalUsers:"전체 사용자",totalServers:"서버",searchClients:"사용자 검색…",searchServers:"서버 검색…",expiringSoon:"7일 이내 만료",quickActions:"빠른 작업",bulkExport:"모든 설정 내보내기",backup:"백업 (JSON)",client:"사용자",none:"없음",copied:"복사됨",saved:"저장됨",deleted:"삭제됨"},
zh:{subs:"🔗 订阅",stacks:"🧩 版本",tunnels:"🚇 隧道",vps:"🖥️ VPS",tagline:"管理你自己的 VPN 服务器",dashboard:"仪表盘",servers:"服务器",clients:"用户",config:"配置与二维码",activity:"日志与错误",settings:"设置",help:"帮助",addServer:"添加服务器",addClient:"添加用户",save:"保存",cancel:"取消",active:"活跃",expired:"已过期",disabled:"已禁用",name:"名称",copy:"复制配置",downloadConf:"下载 .conf",edit:"编辑",del:"删除",totalUsers:"用户总数",totalServers:"服务器",searchClients:"搜索用户…",searchServers:"搜索服务器…",expiringSoon:"7 天内到期",quickActions:"快捷操作",bulkExport:"导出全部配置",backup:"备份 (JSON)",client:"用户",none:"无",copied:"已复制",saved:"已保存",deleted:"已删除"},
hi:{subs:"🔗 सब्सक्रिप्शन",stacks:"🧩 संस्करण",tunnels:"🚇 टनल",vps:"🖥️ VPS",tagline:"अपना VPN सर्वर प्रबंधित करें",dashboard:"डैशबोर्ड",servers:"सर्वर",clients:"उपयोगकर्ता",config:"कॉन्फ़िग और QR",activity:"लॉग और त्रुटियाँ",settings:"सेटिंग्स",help:"सहायता",addServer:"सर्वर जोड़ें",addClient:"उपयोगकर्ता जोड़ें",save:"सहेजें",cancel:"रद्द करें",active:"सक्रिय",expired:"समाप्त",disabled:"अक्षम",name:"नाम",copy:"कॉन्फ़िग कॉपी करें",downloadConf:".conf डाउनलोड करें",edit:"बदलें",del:"हटाएँ",totalUsers:"कुल उपयोगकर्ता",totalServers:"सर्वर",searchClients:"उपयोगकर्ता खोजें…",searchServers:"सर्वर खोजें…",expiringSoon:"7 दिनों में समाप्त",quickActions:"त्वरित कार्य",bulkExport:"सभी कॉन्फ़िग निर्यात करें",backup:"बैकअप (JSON)",client:"उपयोगकर्ता",none:"कोई नहीं",copied:"कॉपी हुआ",saved:"सहेजा गया",deleted:"हटाया गया"},
ur:{subs:"🔗 سبسکرپشن",stacks:"🧩 ایڈیشنز",tunnels:"🚇 ٹنلز",vps:"🖥️ VPS",tagline:"اپنا VPN سرور چلائیں",dashboard:"ڈیش بورڈ",servers:"سرورز",clients:"صارفین",config:"کنفگ اور QR",activity:"لاگز اور غلطیاں",settings:"ترتیبات",help:"مدد",addServer:"سرور شامل کریں",addClient:"صارف شامل کریں",save:"محفوظ کریں",cancel:"منسوخ کریں",active:"فعال",expired:"میعاد ختم",disabled:"غیر فعال",name:"نام",copy:"کنفگ کاپی کریں",downloadConf:".conf ڈاؤن لوڈ کریں",edit:"تبدیل کریں",del:"حذف کریں",totalUsers:"کل صارفین",totalServers:"سرورز",searchClients:"صارف تلاش کریں…",searchServers:"سرور تلاش کریں…",expiringSoon:"7 دن میں میعاد ختم",quickActions:"فوری اعمال",bulkExport:"تمام کنفگ برآمد کریں",backup:"بیک اپ (JSON)",client:"صارف",none:"کوئی نہیں",copied:"کاپی ہو گیا",saved:"محفوظ ہو گیا",deleted:"حذف ہو گیا"}

};
let lang=localStorage.getItem("svp-lang")||"en";
const t=k=>(I18N[lang]&&I18N[lang][k])||I18N.en[k]||k;
const uid=()=>Math.random().toString(36).slice(2,10);
let state,recoveredCorrupt=false;const LOG_CAP=500;let _saveWarned=false;const _pendingLogs=[];
function defaultState(){return{servers:[],clients:[],plans:defaultPlans(),orders:[],coupons:[],resellers:[],settings:{panelName:"Secure VPN Panel",dns:"1.1.1.1, 1.0.0.1",mtu:1420,port:51820,keepalive:25,theme:"#2563eb",logo:"🛡️",themeMode:"auto",domain:"",subDomain:"",subPath:"/sub",cfZone:""},log:[]};}
function redact(txt){return String(txt??"")
  .replace(/Bearer\s+[A-Za-z0-9._~+/=-]+/gi,"Bearer [redacted]")
  .replace(/(token|private_?key|privkey|password)\s*[:=]\s*\S+/gi,"$1=[redacted]")
  .replace(/[A-Za-z0-9+/]{43}=/g,"[key-redacted]");}
function sanitizeState(d){
  const base=defaultState();if(!d||typeof d!=="object"||Array.isArray(d))return null;
  if(!Array.isArray(d.servers)||!Array.isArray(d.clients))return null;
  const obj=a=>a.filter(x=>x&&typeof x==="object"&&!Array.isArray(x));
  base.servers=obj(d.servers);base.clients=obj(d.clients);
  if(Array.isArray(d.plans))base.plans=obj(d.plans);
  base.orders=Array.isArray(d.orders)?obj(d.orders):[];
  base.coupons=Array.isArray(d.coupons)?obj(d.coupons):[];
  base.resellers=Array.isArray(d.resellers)?obj(d.resellers):[];
  if(d.settings&&typeof d.settings==="object"&&!Array.isArray(d.settings))
    base.settings={...base.settings,...d.settings};
  base.log=Array.isArray(d.log)?obj(d.log).map(e=>({at:String(e.at||new Date().toISOString()),
    level:["info","warn","error"].includes(e.level)?e.level:"info",msg:redact(e.msg||"")})).slice(0,LOG_CAP):[];
  return base;}
function load(){
  let raw=null;try{raw=localStorage.getItem("svp-state");}catch(e){}
  if(!raw){state=defaultState();return;}
  try{const parsed=sanitizeState(JSON.parse(raw));if(!parsed)throw new Error("invalid shape");state=parsed;}
  catch(e){ // corrupt data: keep a backup copy, start clean, tell the user
    recoveredCorrupt=true;
    try{localStorage.setItem("svp-state-corrupt-"+Date.now(),raw);}catch(_){}
    state=defaultState();}
}
function save(){try{localStorage.setItem("svp-state",JSON.stringify(state));}
  catch(e){if(!_saveWarned){_saveWarned=true;
    setTimeout(()=>toast("⚠️ Could not save (storage full/blocked). Export a backup now."),0);}}}
function log(msg,level="info"){
  const entry={at:new Date().toISOString(),level:["info","warn","error"].includes(level)?level:"info",msg:redact(msg)};
  if(!state){_pendingLogs.push(entry);return;}
  state.log.unshift(entry);state.log=state.log.slice(0,LOG_CAP);save();
  if($("activityList"))renderLog();}
function logError(context,err){const m=context+": "+((err&&err.message)||err||"unknown error");
  log(m,"error");toast("⛔ "+redact(m));}
window.addEventListener("error",e=>{try{log("Uncaught error: "+(e.message||"unknown")+
  (e.filename?" ("+String(e.filename).split("/").pop()+":"+(e.lineno||"?")+")":""),"error");}catch(_){}});
window.addEventListener("unhandledrejection",e=>{try{log("Unhandled rejection: "+
  ((e.reason&&e.reason.message)||e.reason||"unknown"),"error");}catch(_){}});
function toast(msg){const el=$("toast");if(!el)return;el.textContent=msg;el.classList.remove("hidden");
  clearTimeout(toast._h);toast._h=setTimeout(()=>el.classList.add("hidden"),3200);}
function esc(s){return String(s??"").replace(/[&<>"']/g,c=>({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;","'":"&#39;"}[c]));}
function clientStatus(c){if(c.disabled)return"disabled";if(c.expiry&&new Date(c.expiry)<new Date(new Date().toDateString()))return"expired";return"active";}
function daysLeft(c){if(!c.expiry)return null;return Math.ceil((new Date(c.expiry)-new Date(new Date().toDateString()))/864e5);}
function applyLang(){document.documentElement.lang=lang;document.documentElement.dir=(lang==="fa"||lang==="ar"||lang==="ur")?"rtl":"ltr";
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
 renderServers();renderClients();renderConfigOptions();renderLog();renderSettings();if(typeof renderSubOptions==="function")renderSubOptions();if(typeof renderSales==="function")renderSales();
}
function renderServers(){
 const q=($("serverSearch").value||"").toLowerCase();
 const rf=$("serverRegionFilter")?$("serverRegionFilter").value:"all";
 const sort=$("serverSort")?$("serverSort").value:"name";
 const list=state.servers.filter(s=>JSON.stringify(s).toLowerCase().includes(q)&&(rf==="all"||s.region===rf))
  .sort((a,b)=>sort==="location"?locLabel(a).localeCompare(locLabel(b)):sort==="region"?(a.region||"").localeCompare(b.region||"")||locLabel(a).localeCompare(locLabel(b)):a.name.localeCompare(b.name));
 $("serverList").innerHTML=list.length?list.map(s=>`<div class="item"><h3>${esc(locLabel(s))} ${esc(s.name)}</h3>
  <div class="meta" dir="ltr">${esc(s.endpoint)} · ${esc(s.subnet||"")} · DNS ${esc(s.dns||state.settings.dns)}</div>
  <div class="meta">${esc(locLabel(s))}${s.region?" · "+esc(s.region):""}${s.location?" · "+esc(s.location):""} ${s.status?"· "+esc(s.status):""}</div>
  <div class="row"><button class="btn small" data-edit-server="${s.id}">${t("edit")}</button>
  <button class="btn small" data-copy-endpoint="${esc(s.endpoint)}">${t("copy")}</button>
  <button class="btn small danger" data-del-server="${s.id}">${t("del")}</button></div></div>`).join("")
  :`<p class="muted">${t("none")}</p>`;
 document.querySelectorAll("[data-edit-server]").forEach(b=>b.onclick=()=>editServer(b.dataset.editServer));
 document.querySelectorAll("[data-del-server]").forEach(b=>b.onclick=()=>{if(confirm(t("confirmDelete"))){state.servers=state.servers.filter(x=>x.id!==b.dataset.delServer);log("Server deleted");save();render();toast(t("deleted"));}});
 document.querySelectorAll("[data-copy-endpoint]").forEach(b=>b.onclick=()=>copyText(b.dataset.copyEndpoint));
 $("cfServer").innerHTML=state.servers.map(s=>`<option value="${s.id}">${esc(locLabel(s))} ${esc(s.name)}</option>`).join("");
}
function renderClients(){
 const q=($("clientSearch").value||"").toLowerCase(),f=$("clientFilter").value;
 const list=state.clients.filter(c=>(f==="all"||clientStatus(c)===f)&&JSON.stringify(c).toLowerCase().includes(q));
 $("clientList").innerHTML=list.length?list.map(c=>{const st=clientStatus(c),d=daysLeft(c),srv=state.servers.find(s=>s.id===c.serverId);
  const traffic=c.trafficLimit>0?`${c.trafficUsed||0} / ${c.trafficLimit} GB`:`${c.trafficUsed||0} GB (${t("unlimited")})`;
  return `<div class="item"><h3>${esc(c.name)} <span class="badge ${st}">${t(st)}</span>${d!==null&&d>=0&&d<=7?` <span class="badge soon">${d} ${t("daysLeft")}</span>`:""}</h3>
  <div class="meta">${esc(srv?srv.name:"—")} · <span dir="ltr">${esc(c.ip||"")}</span> · ${traffic}${c.expiry?" · "+esc(c.expiry):""}${c.plan?" · "+esc(c.plan):""}${c.device?" · 📱 "+esc(c.device):""}${c.oneTime?" · 1️⃣ one-time":""}${c.deviceLimit?" · ≤"+c.deviceLimit+" dev":""}</div>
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
const LEVEL_ICON={info:"ℹ️",warn:"⚠️",error:"⛔"};
function filteredLogs(){const lv=$("logLevelFilter")?$("logLevelFilter").value:"all";
 const q=($("logSearch")?$("logSearch").value:"").trim().toLowerCase();
 return state.log.filter(e=>(lv==="all"||(e.level||"info")===lv)&&(!q||String(e.msg).toLowerCase().includes(q)));}
function renderLog(){const el=$("activityList");if(!el)return;const rows=filteredLogs();
 el.innerHTML=rows.length?rows.map(e=>`<li>${LEVEL_ICON[e.level||"info"]||"ℹ️"} <span class="muted">${esc(new Date(e.at).toLocaleString())}</span> — ${esc(e.msg)}</li>`).join(""):`<li class="muted">${t("none")}</li>`;
 const c=$("logCount");if(c){const errs=state.log.filter(e=>e.level==="error").length;
  c.textContent=rows.length+" / "+state.log.length+" entries"+(errs?" · ⛔ "+errs+" error(s)":"");}}
function logText(){return filteredLogs().map(e=>`[${e.at}] [${(e.level||"info").toUpperCase()}] ${e.msg}`).join("\n");}
async function runHealthCheck(){
 const rows=[];const add=(ok,label,detail)=>rows.push({ok,label,detail});
 try{localStorage.setItem("svp-health-test","1");const ok=localStorage.getItem("svp-health-test")==="1";
   localStorage.removeItem("svp-health-test");add(ok,"Local storage",ok?"read/write OK":"read/write failed");}
 catch(e){add(false,"Local storage","blocked or full: "+e.message);}
 add(!!(window.crypto&&crypto.getRandomValues),"Secure random (crypto)",window.crypto?"available":"missing");
 add(!!(window.crypto&&crypto.subtle),"WebCrypto (key generation)",crypto&&crypto.subtle?"available":"unavailable — use wg genkey");
 if(window.crypto&&crypto.subtle){try{await crypto.subtle.generateKey({name:"X25519"},true,["deriveBits"]);
   add(true,"X25519 key generation","supported in this browser");}
  catch(e){add(false,"X25519 key generation","not supported — generate keys with wg genkey");}}
 add("serviceWorker" in navigator,"Service worker (offline)",("serviceWorker" in navigator)?"supported":"not supported");
 add(navigator.onLine,"Network",navigator.onLine?"online":"offline (panel still works locally)");
 const size=((localStorage.getItem("svp-state")||"").length/1024).toFixed(1);
 add(true,"Panel data",state.servers.length+" server(s), "+state.clients.length+" user(s), ~"+size+" KB stored");
 const errs=state.log.filter(e=>e.level==="error").length;
 add(errs===0,"Logged errors",errs?errs+" error(s) in log — see above":"none");
 add(true,"Version","v"+VERSION+" (Multi-stack)");
 const el=$("healthList");if(el)el.innerHTML=rows.map(r=>
  `<li>${r.ok?"✅":"⚠️"} <b>${esc(r.label)}</b> — ${esc(r.detail)}</li>`).join("");
 const bad=rows.filter(r=>!r.ok).length;
 log("Self-check run: "+(rows.length-bad)+"/"+rows.length+" OK",bad?"warn":"info");
 return rows;}
function renderSettings(){$("setPanelName").value=state.settings.panelName;$("setDns").value=state.settings.dns;$("setMtu").value=state.settings.mtu;$("setPort").value=state.settings.port;$("setKeepalive").value=state.settings.keepalive;if($("setTheme"))$("setTheme").value=state.settings.theme||"#2563eb";if($("setLogo"))$("setLogo").value=state.settings.logo||"🛡️";if($("setThemeMode"))$("setThemeMode").value=state.settings.themeMode||"auto";if($("setDomain"))$("setDomain").value=state.settings.domain||"";if($("setSubDomain"))$("setSubDomain").value=state.settings.subDomain||"";if($("setSubPath"))$("setSubPath").value=state.settings.subPath||"/sub";if($("setCfZone"))$("setCfZone").value=state.settings.cfZone||"";}
function buildConfig(c){
 const s=state.servers.find(x=>x.id===c.serverId)||{};
 const allowed=c.routing==="split"&&c.allowedIps?c.allowedIps:"0.0.0.0/0, ::/0";
 const presetNote=(c.preset==="gaming"?"# Preset: gaming (low ping) — prefer a nearby server\n":c.preset==="night"?"# Preset: night download\n":"")
 +(c.device?"# Device profile: "+c.device+"\n":"")
 +(c.oneTime?"# ONE-TIME config: delete after first use; admin must revoke this peer on the server after use.\n":"")
 +(c.expiry?"# Expires: "+c.expiry+" (enforced by admin/server, not by this file)\n":"")
 +((c.schedOn||c.schedOff)?"# Schedule reminder: on "+(c.schedOn||"—")+" / off "+(c.schedOff||"—")+" (set this in your VPN app; note only)\n":"");const mtu=c.preset==="gaming"?1280:state.settings.mtu;return `[Interface]\n# ${locLabel(s)} ${c.name} @ ${s.name||""}${c.plan?" · plan "+c.plan:""}${c.deviceLimit?" · devices ≤ "+c.deviceLimit:""}${c.speedLimit?" · speed ≤ "+c.speedLimit+" Mbps (server-enforced)":""}\n${presetNote}PrivateKey = ${c.privKey||"REPLACE_WITH_CLIENT_PRIVATE_KEY"}\nAddress = ${c.ip||"10.8.0.2/32"}\nDNS = ${s.dns||state.settings.dns}\nMTU = ${mtu}\n\n[Peer]\nPublicKey = ${s.pubKey||"REPLACE_WITH_SERVER_PUBLIC_KEY"}\nEndpoint = ${s.endpoint||"vpn.example.com:"+state.settings.port}\nAllowedIPs = ${allowed}\nPersistentKeepalive = ${state.settings.keepalive}\n`;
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
 catch(e){$("qrBox").innerHTML=`<p class="muted">QR too large / unavailable: ${esc(e.message||e)}</p>`;
   if(renderConfig._qrErr!==String(e.message||e)){renderConfig._qrErr=String(e.message||e);
     log("QR generation failed: "+(e.message||e),"warn");}}
 if(errs.length&&renderConfig._valErr!==errs[0]){renderConfig._valErr=errs[0];
   log("Config validation: "+errs.join("; "),"warn");toast("⚠️ "+errs[0]);}
}
async function copyText(txt){try{if(navigator.clipboard&&window.isSecureContext){
   await navigator.clipboard.writeText(txt);}
  else{const ta=document.createElement("textarea");ta.value=txt;ta.style.position="fixed";ta.style.opacity="0";
   document.body.appendChild(ta);ta.select();document.execCommand("copy");ta.remove();}
  toast(t("copied"));}
 catch(e){logError("Copy failed",e);}}
function download(name,content,type="text/plain"){try{const a=document.createElement("a");
 a.href=URL.createObjectURL(new Blob([content],{type}));a.download=name;document.body.appendChild(a);a.click();a.remove();
 setTimeout(()=>URL.revokeObjectURL(a.href),2000);log("Downloaded file: "+name);}
 catch(e){logError("Download failed ("+name+")",e);}}
function printCard(id){const c=state.clients.find(x=>x.id===id);if(!c)return;const w=window.open("","_blank");
 if(!w){logError("Print card blocked by popup blocker",new Error("allow popups for this site"));return;}
 w.document.write(`<title>${esc(c.name)}</title><h1>${esc(c.name)}</h1><p>Status: ${clientStatus(c)} · Expiry: ${esc(c.expiry||"-")}</p><pre>${esc(buildConfig(c))}</pre><p>Keep this private — it contains a private key.</p>`);w.document.close();w.print();}

function switchTab(name){document.querySelectorAll(".tab").forEach(b=>b.classList.toggle("active",b.dataset.tab===name));
 document.querySelectorAll(".panel-section").forEach(s=>s.classList.toggle("active",s.id==="tab-"+name));}
function editServer(id){const s=state.servers.find(x=>x.id===id);if(!s)return;switchTab("servers");
 $("sfId").value=s.id;$("sfName").value=s.name;$("sfEndpoint").value=s.endpoint;$("sfPubKey").value=s.pubKey||"";
 $("sfDns").value=s.dns||"";$("sfSubnet").value=s.subnet||"";$("sfLocation").value=s.location||"";if($("sfLocationPick"))$("sfLocationPick").value=s.locationCode||"";$("sfStatus").value=s.status||"";
 $("serverForm").classList.remove("hidden");$("sfName").focus();}
function editClient(id){const c=state.clients.find(x=>x.id===id);if(!c)return;switchTab("clients");
 $("cfId").value=c.id;$("cfName").value=c.name;$("cfServer").value=c.serverId;$("cfIp").value=c.ip||"";
 $("cfPrivKey").value=c.privKey||"";$("cfPubKey").value=c.pubKey||"";$("cfExpiry").value=c.expiry||"";
 $("cfTrafficLimit").value=c.trafficLimit||0;$("cfTrafficUsed").value=c.trafficUsed||0;
 $("cfRouting").value=c.routing||"full";$("cfAllowedIps").value=c.allowedIps||"";$("cfDisabled").checked=!!c.disabled;$("cfNotes").value=c.notes||"";if($("cfPlan"))$("cfPlan").value=c.plan||"";if($("cfDiscount"))$("cfDiscount").value=c.discount||"";if($("cfDeviceLimit"))$("cfDeviceLimit").value=c.deviceLimit||0;if($("cfSpeedLimit"))$("cfSpeedLimit").value=c.speedLimit||0;if($("cfPreset"))$("cfPreset").value=c.preset||"";if($("cfDevice"))$("cfDevice").value=c.device||"";
 if($("cfOneTime"))$("cfOneTime").checked=!!c.oneTime;
 if($("cfSchedOn"))$("cfSchedOn").value=c.schedOn||"";if($("cfSchedOff"))$("cfSchedOff").value=c.schedOff||"";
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
  $("genKeysMsg").textContent="✓";log("Key pair generated in browser");
 }catch(e){$("genKeysMsg").textContent="X25519 not supported in this browser — generate keys with `wg genkey` on the server instead.";
  log("Key generation failed (X25519 unsupported): "+(e.message||e),"warn");}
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
function applyThemeMode(){
 const mode=(state&&state.settings&&state.settings.themeMode)||localStorage.getItem("svp-theme-mode")||"auto";
 const dark=mode==="dark"||(mode==="auto"&&window.matchMedia&&matchMedia("(prefers-color-scheme: dark)").matches);
 document.body.classList.toggle("dark",!!dark);
 const b=$("themeBtn");if(b)b.textContent=mode==="auto"?"🌓":(dark?"☀️":"🌙");}
function init(){
 load();
 // migrate old manual theme choice
 if(!state.settings.themeMode)state.settings.themeMode=localStorage.getItem("svp-theme")||"auto";
 _pendingLogs.splice(0).forEach(e=>state.log.unshift(e));
 state.log=state.log.slice(0,LOG_CAP);
 if(recoveredCorrupt){log("Stored panel data was corrupt and could not be read. A backup copy was kept in this browser (localStorage key starting svp-state-corrupt-) and the panel started clean.","error");
   setTimeout(()=>toast("⚠️ Saved data was corrupt — started clean. See Logs."),600);}
 applyThemeMode();
 if(window.matchMedia)matchMedia("(prefers-color-scheme: dark)").addEventListener?.("change",applyThemeMode);
 window.addEventListener("online",()=>log("Browser is back online"));
 window.addEventListener("offline",()=>log("Browser went offline (panel keeps working locally)","warn"));
 document.querySelectorAll(".tab").forEach(b=>b.onclick=()=>switchTab(b.dataset.tab));
 $("langSelect").onchange=e=>{lang=e.target.value;localStorage.setItem("svp-lang",lang);applyLang();};
 $("themeBtn").onclick=()=>{const order=["auto","dark","light"];
   const cur=state.settings.themeMode||"auto";
   state.settings.themeMode=order[(order.indexOf(cur)+1)%order.length];
   localStorage.setItem("svp-theme-mode",state.settings.themeMode);save();applyThemeMode();renderSettings();
   toast("Theme: "+state.settings.themeMode);log("Theme mode: "+state.settings.themeMode);};
 $("serverSearch").oninput=renderServers;if($("serverRegionFilter"))$("serverRegionFilter").onchange=renderServers;if($("serverSort"))$("serverSort").onchange=renderServers;fillLocationPick();$("clientSearch").oninput=renderClients;$("clientFilter").onchange=renderClients;
 $("addServerBtn").onclick=$("qaAddServer").onclick=()=>{switchTab("servers");$("serverForm").reset();$("sfId").value="";$("sfDns").value=state.settings.dns;$("sfSubnet").value="10.8.0.0/24";$("serverForm").classList.remove("hidden");};
 $("addClientBtn").onclick=$("qaAddClient").onclick=()=>{if(!state.servers.length){toast(t("noServer"));return;}switchTab("clients");$("clientForm").reset();$("cfId").value="";$("cfIp").value=nextIp();$("clientForm").classList.remove("hidden");};
 $("sfCancel").onclick=()=>$("serverForm").classList.add("hidden");
 $("cfCancel").onclick=()=>$("clientForm").classList.add("hidden");
 $("serverForm").onsubmit=e=>{e.preventDefault();const id=$("sfId").value||uid();
   const s={id,name:$("sfName").value.trim(),endpoint:$("sfEndpoint").value.trim(),pubKey:$("sfPubKey").value.trim(),dns:$("sfDns").value.trim(),subnet:$("sfSubnet").value.trim(),location:$("sfLocation").value.trim(),status:$("sfStatus").value.trim(),...locFields($("sfLocationPick")?$("sfLocationPick").value:"")};
   const i=state.servers.findIndex(x=>x.id===id);if(i>=0)state.servers[i]=s;else state.servers.push(s);
   log("Server saved: "+s.name);save();$("serverForm").classList.add("hidden");render();toast(t("saved"));};
 $("clientForm").onsubmit=e=>{e.preventDefault();const id=$("cfId").value||uid();
   const c={id,name:$("cfName").value.trim(),serverId:$("cfServer").value,ip:$("cfIp").value.trim(),privKey:$("cfPrivKey").value.trim(),pubKey:$("cfPubKey").value.trim(),expiry:$("cfExpiry").value,trafficLimit:+$("cfTrafficLimit").value||0,trafficUsed:+$("cfTrafficUsed").value||0,routing:$("cfRouting").value,allowedIps:$("cfAllowedIps").value.trim(),disabled:$("cfDisabled").checked,notes:$("cfNotes").value.trim(),plan:$("cfPlan")?$("cfPlan").value:"",discount:$("cfDiscount")?$("cfDiscount").value.trim():"",deviceLimit:$("cfDeviceLimit")?+$("cfDeviceLimit").value||0:0,speedLimit:$("cfSpeedLimit")?+$("cfSpeedLimit").value||0:0,preset:$("cfPreset")?$("cfPreset").value:"",device:$("cfDevice")?$("cfDevice").value.trim():"",
   oneTime:$("cfOneTime")?$("cfOneTime").checked:false,
   schedOn:$("cfSchedOn")?$("cfSchedOn").value:"",schedOff:$("cfSchedOff")?$("cfSchedOff").value:""};
   const i=state.clients.findIndex(x=>x.id===id);if(i>=0)state.clients[i]=c;else state.clients.push(c);
   log("Client saved: "+c.name);save();$("clientForm").classList.add("hidden");render();toast(t("saved"));};
 $("genKeysBtn").onclick=genKeys;
 $("configClient").onchange=renderConfig;
 $("copyConfigBtn").onclick=()=>copyText($("configPreview").textContent);
 $("copyPeerBtn").onclick=()=>copyText($("peerPreview").textContent);
 $("downloadConfigBtn").onclick=()=>{const c=state.clients.find(x=>x.id===$("configClient").value);if(c){download(c.name.replace(/[^\w-]+/g,"_")+".conf",buildConfig(c));log("Config downloaded: "+c.name);}};
 $("bulkExportBtn").onclick=$("qaBulk").onclick=bulkExport;
 $("exportBtn").onclick=$("qaBackup").onclick=exportJson;
 $("importFile").onchange=e=>{const f=e.target.files[0];e.target.value="";if(!f)return;
  if(f.size>5*1024*1024){logError("Import rejected",new Error("file larger than 5 MB"));return;}
  f.text().then(txt=>{try{const clean=sanitizeState(JSON.parse(txt));
   if(!clean)throw new Error("not a Secure VPN Panel backup (servers/clients arrays missing)");
   const prevLog=state.log;state=clean;state.log=[...clean.log,...prevLog].slice(0,LOG_CAP);
   log("Backup imported ("+clean.servers.length+" servers, "+clean.clients.length+" users)");
   save();applyThemeMode();applyLang();toast(t("saved"));}
   catch(err){logError("Import failed",err);}})
  .catch(err=>logError("Could not read import file",err));};
 $("resetBtn").onclick=()=>{if(confirm(t("confirmDelete"))){state=defaultState();
   log("All local panel data erased by user","warn");save();applyThemeMode();applyLang();}};
 $("clearLogBtn").onclick=()=>{state.log=[];log("Log cleared by user");save();renderLog();};
 if($("logLevelFilter"))$("logLevelFilter").onchange=renderLog;
 if($("logSearch"))$("logSearch").oninput=renderLog;
 if($("exportLogBtn"))$("exportLogBtn").onclick=()=>download("secure-vpn-panel-log.txt",
   "Secure VPN Panel v"+VERSION+" log — exported "+new Date().toISOString()+"\n"+logText());
 if($("copyLogBtn"))$("copyLogBtn").onclick=()=>copyText(logText()||"(empty log)");
 if($("healthBtn"))$("healthBtn").onclick=()=>runHealthCheck();
 $("settingsForm").onsubmit=e=>{e.preventDefault();state.settings={panelName:$("setPanelName").value.trim()||"Secure VPN Panel",dns:$("setDns").value.trim(),mtu:+$("setMtu").value||1420,port:+$("setPort").value||51820,keepalive:+$("setKeepalive").value||0,theme:$("setTheme")?$("setTheme").value:"#2563eb",logo:$("setLogo")?$("setLogo").value.trim()||"🛡️":"🛡️",
   themeMode:$("setThemeMode")?$("setThemeMode").value:"auto",domain:$("setDomain")?$("setDomain").value.trim().replace(/^https?:\/\//,"").replace(/\/$/,""):"",subDomain:$("setSubDomain")?$("setSubDomain").value.trim().replace(/^https?:\/\//,"").replace(/\/$/,""):"",subPath:($("setSubPath")?$("setSubPath").value.trim():"/sub")||"/sub",cfZone:$("setCfZone")?$("setCfZone").value.trim():""};
   localStorage.setItem("svp-theme-mode",state.settings.themeMode);
   log("Settings saved");save();applyThemeMode();applyLang();toast(t("saved"));};
 document.addEventListener("keydown",e=>{
   if(/INPUT|TEXTAREA|SELECT/.test(document.activeElement.tagName))return;
   const tabs=["dashboard","servers","vps","clients","config","tunnels","stacks","activity","settings"];
   if(e.ctrlKey||e.metaKey||e.altKey)return;
   if(e.key>="1"&&e.key<="9")switchTab(tabs[+e.key-1]);
   else if(e.key==="/"){e.preventDefault();switchTab("clients");$("clientSearch").focus();}
   else if(e.key.toLowerCase()==="d")$("themeBtn").click();
   else if(e.key.toLowerCase()==="l"){switchTab("activity");renderLog();}
   else if(e.key.toLowerCase()==="b")exportJson();
   else if(e.key.toLowerCase()==="s")switchTab("stacks");
   else if(e.key==="?")switchTab("help");
 });
 injectExtras();applyLang();runHealthCheck();
 if("serviceWorker" in navigator&&location.protocol.startsWith("http"))
   navigator.serviceWorker.register("sw.js").catch(e=>log("Service worker registration failed: "+(e.message||e),"warn"));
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
  let res;const ctl=("AbortController" in window)?new AbortController():null;
  const timer=ctl?setTimeout(()=>ctl.abort(),15000):null;
  try{
    res=await fetch(url.replace(/\/+$/,"")+path,{...opts,signal:ctl?ctl.signal:undefined,headers:{"Authorization":"Bearer "+(token||""),"Content-Type":"application/json",...(opts.headers||{})}});
  }catch(e){
    if(e&&e.name==="AbortError")throw new Error("Agent timed out after 15s. Check the VPS, agent service and HTTPS proxy.");
    throw new Error("Unreachable agent. Check the URL, that the agent is running (systemctl status svp-agent), DNS/firewall, and that SVP_CORS_ORIGINS allows this panel origin ("+location.origin+").");
  }
  let data={};try{data=await res.json();}catch(e){}
  if(res.status===401)throw new Error("401 unauthorized — wrong token. Compare it with /etc/secure-vpn-panel/agent.env on the VPS.");
  if(res.status===429)throw new Error("429 rate limited — wait a minute and retry.");
  if(!res.ok)throw new Error("Agent error "+res.status+": "+(data.error||res.statusText));
  if(timer)clearTimeout(timer);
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
    catch(e){$("vpsStatus").textContent="⚠️ "+e.message;
      log("Remove VPS peer failed: "+e.message,"error");}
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
    $("vpsStatus").textContent="Testing…";log("VPS connection test started");
    try{
      const s=await vpsFetch("/api/status");
      const wg=s.wireguard||{};
      $("vpsStatus").textContent="✅ Connected to agent v"+s.version;
      $("vpsLive").innerHTML=`Uptime <b>${Math.floor(s.uptime_seconds/60)} min</b> · load <b>${(s.load_average||[]).map(x=>x.toFixed(2)).join(" / ")||"—"}</b><br>`+
        (wg.available?`WireGuard <b>${esc(wg.interface)}</b>: <b>${wg.peer_count}</b> peer(s)`:`⚠️ WireGuard unavailable on the VPS (is <span dir="ltr">wg</span> installed and the interface up?)`);
      renderVpsPeers(wg.peers||[]);log("VPS connection tested OK");
    }catch(err){$("vpsStatus").textContent="⚠️ "+err.message;$("vpsLive").textContent="Not connected.";
      log("VPS connection test failed: "+err.message,"error");}
  };
  $("vpsPeersBtn").onclick=async()=>{
    vpsSaveCfg({url:$("vpsUrl").value.trim(),token:$("vpsToken").value.trim()});
    log("Fetching peers from VPS…");
    try{const r=await vpsFetch("/api/peers");renderVpsPeers(r.peers);
      log("Fetched "+(r.peers?r.peers.length:0)+" peer(s) from VPS");
      $("vpsStatus").textContent=r.wireguard_available?"✅ Peers fetched from VPS":"⚠️ Agent reachable, but WireGuard unavailable on the VPS";}
    catch(err){$("vpsStatus").textContent="⚠️ "+err.message;
      log("Fetch peers failed: "+err.message,"error");}
  };
  $("vpsForgetBtn").onclick=()=>{localStorage.removeItem("svp-vps");$("vpsUrl").value="";$("vpsToken").value="";
    log("VPS token forgotten in this browser","warn");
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
    }catch(err){$("vpsStatus").textContent="⚠️ "+err.message;
      log("Push user to VPS failed: "+err.message,"error");}
  };
}
function initExtras11(){
  // Bulk create users
  $("bulkCreateBtn").onclick=()=>{
    if(!state.servers.length){toast(t("noServer"));return;}
    const nRaw=prompt("How many users? (1-200)","10");if(nRaw===null)return;
    const n=Math.min(200,Math.max(1,parseInt(nRaw,10)||0));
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
    const f=e.target.files[0];e.target.value="";if(!f)return;
    if(!state.servers.length){logError("CSV import",new Error("add a server first"));return;}
    if(f.size>5*1024*1024){logError("CSV import rejected",new Error("file larger than 5 MB"));return;}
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
    }).catch(err=>logError("CSV import failed",err));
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
    const head="# ✈️ Travel bundle for "+c.name+" — generated "+new Date().toISOString()+"\n"
      +"# Import one config per server into WireGuard before you travel; test each one.\n"
      +"# Keep this file private: it contains a private key.\n\n";
    const bundle=head+state.servers.map(s=>`# ===== ${c.name} @ ${s.name}.conf =====\n${buildConfig({...c,serverId:s.id})}`).join("\n");
    download(c.name.replace(/[^\w-]+/g,"_")+"-travel-bundle.txt",bundle);
    log("Travel bundle exported: "+c.name+" ("+state.servers.length+" server(s))");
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

/* ===== v1.2.0 Stable: Tunnel builder ===== */
function tunVal(id){const el=$(id);return el?el.value.trim():"";}
function tunPort(id,fallback){const n=parseInt(tunVal(id),10);return (n>=1&&n<=65535)?n:fallback;}
function buildTunnel(){
  const type=tunVal("tunType")||"ssh-socks";
  const server=tunVal("tunServer"),user=tunVal("tunUser")||"root";
  const sshPort=tunPort("tunSshPort",22),local=tunPort("tunLocalPort",1080);
  const rHost=tunVal("tunRemoteHost")||"127.0.0.1",rPort=tunPort("tunRemotePort",8080);
  const host=tunVal("tunHostname"),service=tunVal("tunService")||"http://localhost:8080";
  const netA=tunVal("tunNetA")||"10.10.0.0/24",netB=tunVal("tunNetB")||"10.20.0.0/24";
  const pubA=tunVal("tunPubA"),pubB=tunVal("tunPubB");
  const errs=[];
  const needServer=["ssh-socks","ssh-local","ssh-remote","frp","wstunnel","wg-s2s"].includes(type);
  if(needServer&&!server)errs.push("Server address is required");
  if(server&&/[\s;|&$`"'\\]/.test(server))errs.push("Server address contains invalid characters");
  if(!/^[A-Za-z0-9._-]+$/.test(user))errs.push("SSH user contains invalid characters");
  if(type==="cloudflare"&&!host)errs.push("Public hostname is required for Cloudflare Tunnel");
  if(host&&!/^[A-Za-z0-9.-]+$/.test(host))errs.push("Hostname contains invalid characters");
  if(type==="wg-s2s"){
    [netA,netB].forEach(n=>{if(!/^\d+\.\d+\.\d+\.\d+\/\d+$/.test(n))errs.push("Subnet must look like 10.10.0.0/24: "+n);});
    [pubA,pubB].forEach(k=>{if(k&&!/^[A-Za-z0-9+/]{43}=$/.test(k))errs.push("A WireGuard public key does not look valid (44-char base64)");});
  }
  if(errs.length)return{errs};
  const sshBase=`ssh -p ${sshPort} -N -o ServerAliveInterval=30 -o ExitOnForwardFailure=yes ${user}@${server}`;
  let name="tunnel.txt",out="";
  if(type==="ssh-socks"){
    name="ssh-socks-tunnel.sh";
    out=`#!/bin/sh
# SSH SOCKS proxy tunnel via ${server}
# Then set your browser/app SOCKS5 proxy to 127.0.0.1:${local}
${sshBase} -D 127.0.0.1:${local}

# Auto-reconnect variant (install autossh first):
# autossh -M 0 -p ${sshPort} -N -o ServerAliveInterval=30 -D 127.0.0.1:${local} ${user}@${server}
`;
  }else if(type==="ssh-local"){
    name="ssh-local-forward.sh";
    out=`#!/bin/sh
# Local port forward: localhost:${local} -> ${rHost}:${rPort} (as seen from ${server})
${sshBase} -L 127.0.0.1:${local}:${rHost}:${rPort}

# Auto-reconnect variant:
# autossh -M 0 -p ${sshPort} -N -o ServerAliveInterval=30 -L 127.0.0.1:${local}:${rHost}:${rPort} ${user}@${server}
`;
  }else if(type==="ssh-remote"){
    name="ssh-remote-forward.sh";
    out=`#!/bin/sh
# Remote port forward: ${server}:${rPort} -> your local ${rHost}:${local}
# WARNING: this can expose your local service. On the server, GatewayPorts
# controls whether it binds publicly; firewall ${rPort} deliberately.
${sshBase} -R 127.0.0.1:${rPort}:${rHost}:${local}

# Auto-reconnect variant:
# autossh -M 0 -p ${sshPort} -N -o ServerAliveInterval=30 -R 127.0.0.1:${rPort}:${rHost}:${local} ${user}@${server}
`;
  }else if(type==="wg-s2s"){
    name="wireguard-site-to-site.txt";
    out=`# ===== WireGuard site-to-site: ${netA} <-> ${netB} =====
# 1) On EACH server: wg genkey | tee privatekey | wg pubkey > publickey
# 2) Put each server's public key in the other side's [Peer].
# 3) Enable forwarding: sysctl -w net.ipv4.ip_forward=1 (make it permanent)
# 4) Allow the subnets in each firewall; add routes if the LAN gateway differs.

# ----- Server A (${netA}) : /etc/wireguard/wg1.conf -----
[Interface]
Address = 10.99.0.1/30
ListenPort = 51821
PrivateKey = REPLACE_WITH_SERVER_A_PRIVATE_KEY

[Peer]
# Server B
PublicKey = ${pubB||"REPLACE_WITH_SERVER_B_PUBLIC_KEY"}
Endpoint = ${server}:51821
AllowedIPs = 10.99.0.2/32, ${netB}
PersistentKeepalive = 25

# ----- Server B (${netB}) : /etc/wireguard/wg1.conf -----
[Interface]
Address = 10.99.0.2/30
ListenPort = 51821
PrivateKey = REPLACE_WITH_SERVER_B_PRIVATE_KEY

[Peer]
# Server A
PublicKey = ${pubA||"REPLACE_WITH_SERVER_A_PUBLIC_KEY"}
# Endpoint = REPLACE_WITH_SERVER_A_PUBLIC_HOST:51821   (optional if A dials B)
AllowedIPs = 10.99.0.1/32, ${netA}
PersistentKeepalive = 25

# Start on both:  systemctl enable --now wg-quick@wg1
# Check:          wg show wg1   and   ping 10.99.0.2 / ping 10.99.0.1
`;
  }else if(type==="cloudflare"){
    name="cloudflare-tunnel.yml";
    out=`# Cloudflare Tunnel — expose ${service} at https://${host}
# 1) Install cloudflared on the machine running your service.
# 2) cloudflared tunnel login
# 3) cloudflared tunnel create secure-vpn-panel
# 4) cloudflared tunnel route dns secure-vpn-panel ${host}
# 5) Save this file as ~/.cloudflared/config.yml and run:
#    cloudflared tunnel run secure-vpn-panel
#    (or install as a service: cloudflared service install)
tunnel: REPLACE_WITH_TUNNEL_ID
credentials-file: /home/REPLACE_WITH_USER/.cloudflared/REPLACE_WITH_TUNNEL_ID.json

ingress:
  - hostname: ${host}
    service: ${service}
  - service: http_status:404

# Token alternative (from Cloudflare dashboard, keep it secret):
# cloudflared tunnel run --token REPLACE_WITH_TUNNEL_TOKEN
`;
  }else if(type==="frp"){
    name="frp-tunnel.txt";
    out=`# ===== FRP reverse tunnel via ${server} =====
# Use a long random token on BOTH sides; firewall the ports you open.

# ----- On the VPS: frps.toml -----
bindPort = 7000
auth.method = "token"
auth.token = "REPLACE_WITH_LONG_RANDOM_TOKEN"
# frps -c frps.toml

# ----- On the local machine: frpc.toml -----
serverAddr = "${server}"
serverPort = 7000
auth.method = "token"
auth.token = "REPLACE_WITH_LONG_RANDOM_TOKEN"

[[proxies]]
name = "local-service"
type = "tcp"
localIP = "${rHost}"
localPort = ${local}
remotePort = ${rPort}
# frpc -c frpc.toml
# Then reach your service at ${server}:${rPort}
`;
  }else if(type==="wstunnel"){
    name="wstunnel.txt";
    out=`# wstunnel — TCP/UDP inside WebSocket (useful where only HTTP(S) passes)
# Docs/releases: https://github.com/erebe/wstunnel

# ----- On the VPS (behind your HTTPS reverse proxy, or directly) -----
wstunnel server ws://0.0.0.0:8080
# With TLS + path prefix behind Caddy/Nginx, proxy WebSocket upgrades to :8080.

# ----- On the client: forward local TCP ${local} to ${rHost}:${rPort} -----
wstunnel client -L tcp://127.0.0.1:${local}:${rHost}:${rPort} ws://${server}:8080

# UDP example (e.g. WireGuard over wstunnel; expect extra overhead):
# wstunnel client -L udp://127.0.0.1:51820:${rHost}:51820?timeout_sec=0 ws://${server}:8080
# Then point the WireGuard Endpoint at 127.0.0.1:51820.
`;
  }
  return{name,out,type};
}
function initTunnels(){
  const form=$("tunnelForm");if(!form)return;
  form.onsubmit=e=>{e.preventDefault();
    const r=buildTunnel();
    if(r.errs){$("tunMsg").textContent="⚠️ "+r.errs.join(" · ");
      log("Tunnel generation rejected: "+r.errs.join("; "),"warn");return;}
    $("tunOut").textContent=r.out;$("tunOut").dataset.filename=r.name;
    $("tunMsg").textContent="✅ Generated "+r.name+" — review placeholders before running.";
    log("Tunnel generated: "+r.type+" ("+r.name+")");};
  $("tunCopyBtn").onclick=()=>copyText($("tunOut").textContent);
  $("tunDownloadBtn").onclick=()=>download($("tunOut").dataset.filename||"tunnel.txt",$("tunOut").textContent);
}
document.addEventListener("DOMContentLoaded",initTunnels);


/* ===== v2.2.0: server locations + subscription links + domain/Cloudflare ===== */
const LOCATIONS=[
["DE-FRA","🇩🇪","Germany","Frankfurt","Europe"],["DE-BER","🇩🇪","Germany","Berlin","Europe"],
["NL-AMS","🇳🇱","Netherlands","Amsterdam","Europe"],["FI-HEL","🇫🇮","Finland","Helsinki","Europe"],
["GB-LON","🇬🇧","United Kingdom","London","Europe"],["FR-PAR","🇫🇷","France","Paris","Europe"],
["SE-STO","🇸🇪","Sweden","Stockholm","Europe"],["CH-ZUR","🇨🇭","Switzerland","Zurich","Europe"],
["AT-VIE","🇦🇹","Austria","Vienna","Europe"],["PL-WAW","🇵🇱","Poland","Warsaw","Europe"],
["CZ-PRG","🇨🇿","Czechia","Prague","Europe"],["ES-MAD","🇪🇸","Spain","Madrid","Europe"],
["IT-MIL","🇮🇹","Italy","Milan","Europe"],["NO-OSL","🇳🇴","Norway","Oslo","Europe"],
["DK-CPH","🇩🇰","Denmark","Copenhagen","Europe"],["IE-DUB","🇮🇪","Ireland","Dublin","Europe"],
["TR-IST","🇹🇷","Turkey","Istanbul","Middle East"],["AE-DXB","🇦🇪","UAE","Dubai","Middle East"],
["QA-DOH","🇶🇦","Qatar","Doha","Middle East"],["SA-RUH","🇸🇦","Saudi Arabia","Riyadh","Middle East"],
["IL-TLV","🇮🇱","Israel","Tel Aviv","Middle East"],["IR-THR","🇮🇷","Iran","Tehran (domestic)","Middle East"],
["SG-SIN","🇸🇬","Singapore","Singapore","Asia"],["JP-TYO","🇯🇵","Japan","Tokyo","Asia"],
["JP-OSA","🇯🇵","Japan","Osaka","Asia"],["KR-SEL","🇰🇷","South Korea","Seoul","Asia"],
["HK-HKG","🇭🇰","Hong Kong","Hong Kong","Asia"],["TW-TPE","🇹🇼","Taiwan","Taipei","Asia"],
["IN-BOM","🇮🇳","India","Mumbai","Asia"],["IN-DEL","🇮🇳","India","Delhi","Asia"],
["ID-JKT","🇮🇩","Indonesia","Jakarta","Asia"],["MY-KUL","🇲🇾","Malaysia","Kuala Lumpur","Asia"],
["TH-BKK","🇹🇭","Thailand","Bangkok","Asia"],["VN-HAN","🇻🇳","Vietnam","Hanoi","Asia"],
["US-NYC","🇺🇸","USA","New York","America"],["US-LAX","🇺🇸","USA","Los Angeles","America"],
["US-CHI","🇺🇸","USA","Chicago","America"],["US-DAL","🇺🇸","USA","Dallas","America"],
["US-MIA","🇺🇸","USA","Miami","America"],["CA-TOR","🇨🇦","Canada","Toronto","America"],
["CA-VAN","🇨🇦","Canada","Vancouver","America"],["MX-MEX","🇲🇽","Mexico","Mexico City","America"],
["BR-SAO","🇧🇷","Brazil","São Paulo","America"],["CL-SCL","🇨🇱","Chile","Santiago","America"],
["ZA-JNB","🇿🇦","South Africa","Johannesburg","Africa"],["EG-CAI","🇪🇬","Egypt","Cairo","Africa"],
["NG-LOS","🇳🇬","Nigeria","Lagos","Africa"],["KE-NBO","🇰🇪","Kenya","Nairobi","Africa"],
["AU-SYD","🇦🇺","Australia","Sydney","Oceania"],["AU-MEL","🇦🇺","Australia","Melbourne","Oceania"],
["NZ-AKL","🇳🇿","New Zealand","Auckland","Oceania"]];
function locByCode(code){return LOCATIONS.find(l=>l[0]===code)||null;}
function locFields(code){const l=locByCode(code);return l?{locationCode:l[0],flag:l[1],country:l[2],city:l[3],region:l[4]}:{locationCode:"",flag:"",country:"",city:"",region:""};}
function locLabel(s){if(!s)return"🌍";if(s.flag&&s.city)return s.flag+" "+s.city;const l=locByCode(s.locationCode);return l?l[1]+" "+l[3]:"🌍";}
function fillLocationPick(){const el=$("sfLocationPick");if(!el||el.options.length)return;
 const regions=[...new Set(LOCATIONS.map(l=>l[4]))];
 el.innerHTML='<option value="">🌍 Custom / not set</option>'+regions.map(r=>`<optgroup label="${r}">`+
  LOCATIONS.filter(l=>l[4]===r).map(l=>`<option value="${l[0]}">${l[1]} ${l[2]} — ${l[3]}</option>`).join("")+"</optgroup>").join("");}
function b64utf8(str){return btoa(unescape(encodeURIComponent(str)));}
function parseEndpoint(ep){const m=String(ep||"").match(/^(?:\[([^\]]+)\]|([^:]+))(?::(\d+))?$/);
 return{host:(m&&(m[1]||m[2]))||"vpn.example.com",port:+(m&&m[3])||51820};}
function subRemark(c,s){return (locLabel(s)+" "+(s.name||"server")).trim();}
function wgUri(c,s){const e=parseEndpoint(s.endpoint);
 const q=new URLSearchParams({publickey:s.pubKey||"REPLACE_WITH_SERVER_PUBLIC_KEY",
  address:c.ip||"10.8.0.2/32",dns:(s.dns||state.settings.dns||"1.1.1.1").split(",")[0].trim(),
  mtu:String(state.settings.mtu||1420),allowedips:c.routing==="split"&&c.allowedIps?c.allowedIps:"0.0.0.0/0,::/0"});
 return "wireguard://"+encodeURIComponent(c.privKey||"REPLACE_WITH_CLIENT_PRIVATE_KEY")+"@"+e.host+":"+e.port+"?"+q.toString()+"#"+encodeURIComponent(subRemark(c,s));}
function subPlain(c,servers,extra){const lines=servers.map(s=>wgUri(c,s));
 (extra||"").split(/\r?\n/).map(x=>x.trim()).filter(Boolean).forEach(x=>lines.push(x));return lines.join("\n")+"\n";}
function subClash(c,servers,extra){const yq=v=>'"'+String(v??"").replace(/\\/g,"\\\\").replace(/"/g,'\\"')+'"';
 const proxies=servers.map(s=>{const e=parseEndpoint(s.endpoint);return [
  "  - name: "+yq(subRemark(c,s)),"    type: wireguard","    server: "+yq(e.host),
  "    port: "+e.port,"    ip: "+yq((c.ip||"10.8.0.2/32").split("/")[0]),
  "    private-key: "+yq(c.privKey||"REPLACE_WITH_CLIENT_PRIVATE_KEY"),
  "    public-key: "+yq(s.pubKey||"REPLACE_WITH_SERVER_PUBLIC_KEY"),
  "    allowed-ips: ["+(c.routing==="split"&&c.allowedIps?c.allowedIps.split(",").map(x=>yq(x.trim())).join(", "):"'0.0.0.0/0'")+"]",
  "    udp: true","    mtu: "+(state.settings.mtu||1420)].join("\n");}).join("\n");
 const extraP=parseExtraLinks(extra);const extraYaml=extraP.map(clashProxyYaml).filter(Boolean).join("\n");
 const names=servers.map(s=>"      - "+yq(subRemark(c,s))).concat(extraP.map(x=>"      - "+yq(x.name))).join("\n");
 return "# Secure VPN Panel subscription for "+c.name+" — Clash/Mihomo\nmixed-port: 7890\nallow-lan: false\nmode: rule\nlog-level: info\nproxies:\n"+proxies+((extraYaml?"\n"+extraYaml:""))+"\nproxy-groups:\n  - name: PROXY\n    type: select\n    proxies:\n"+names+"\nrules:\n  - MATCH,PROXY\n";}
function subSingbox(c,servers,extra){return JSON.stringify({log:{level:"info"},
 dns:{servers:[{tag:"dns-remote",address:(state.settings.dns||"1.1.1.1").split(",")[0].trim(),detour:"proxy"}]},
 inbounds:[{type:"tun",tag:"tun-in",address:["172.19.0.1/30"],auto_route:true,strict_route:true}],
 outbounds:[{type:"selector",tag:"proxy",outbounds:servers.map(s=>subRemark(c,s)).concat(parseExtraLinks(extra).map(x=>x.name))},
  ...parseExtraLinks(extra).map(singboxOutbound).filter(Boolean),
  ...servers.map(s=>{const e=parseEndpoint(s.endpoint);return{type:"wireguard",tag:subRemark(c,s),
   server:e.host,server_port:e.port,local_address:[c.ip||"10.8.0.2/32"],
   private_key:c.privKey||"REPLACE_WITH_CLIENT_PRIVATE_KEY",
   peer_public_key:s.pubKey||"REPLACE_WITH_SERVER_PUBLIC_KEY",mtu:state.settings.mtu||1420};}),
  {type:"direct",tag:"direct"}],
 route:{final:"proxy",auto_detect_interface:true}},null,2)+"\n";}
function buildSubscription(c,servers,extra,format){
 if(format==="clash")return subClash(c,servers,extra);
 if(format==="singbox")return subSingbox(c,servers,extra);
 const plain=subPlain(c,servers,extra);
 return format==="base64"?b64utf8(plain)+"\n":plain;}
function subTokenNew(){const a=new Uint8Array(24);
 if(window.crypto&&crypto.getRandomValues)crypto.getRandomValues(a);
 else for(let i=0;i<a.length;i++)a[i]=Math.floor(Math.random()*256);
 return btoa(String.fromCharCode(...a)).replace(/\+/g,"-").replace(/\//g,"_").replace(/=+$/,"");}
function subUrl(c,format){const dom=(state.settings.subDomain||state.settings.domain||"").trim();
 if(!dom||!c||!c.subToken)return"";
 const path=(state.settings.subPath||"/sub").replace(/\/?$/,"");
 return "https://"+dom+path+"/"+c.subToken+(format&&format!=="base64"?"?format="+format:"");}
function subHostingJson(c,servers,extra){const gb=1024**3;
 const entry={body:buildSubscription(c,servers,extra,"base64").trim(),
  bodyClash:buildSubscription(c,servers,extra,"clash"),
  bodySingbox:buildSubscription(c,servers,extra,"singbox"),
  upload:0,download:Math.round((c.trafficUsed||0)*gb),
  total:c.trafficLimit?Math.round(c.trafficLimit*gb):0,
  expire:c.expiry?Math.floor(new Date(c.expiry+"T23:59:59").getTime()/1000):0,
  title:c.name,filename:c.name.replace(/[^\w-]+/g,"_")+".txt"};
 return JSON.stringify({[c.subToken]:entry},null,2);}
function renderSubOptions(){const sel=$("subClient");if(!sel)return;
 const cur=sel.value||($("configClient")?$("configClient").value:"");
 sel.innerHTML=state.clients.map(c=>`<option value="${c.id}">${esc(c.name)}</option>`).join("");
 if(cur&&state.clients.some(c=>c.id===cur))sel.value=cur;
 const box=$("subServers");if(box){const checked=new Set([...box.querySelectorAll("input:checked")].map(i=>i.value));
  box.innerHTML=state.servers.length?state.servers.map(s=>
   `<label class="chip"><input type="checkbox" value="${s.id}" ${!checked.size||checked.has(s.id)?"checked":""}> ${esc(locLabel(s))} ${esc(s.name)}</label>`).join("")
   :'<span class="muted">Add a server first</span>';}}
function currentSub(){const c=state.clients.find(x=>x.id===$("subClient").value);
 const ids=new Set([...document.querySelectorAll("#subServers input:checked")].map(i=>i.value));
 const servers=state.servers.filter(s=>ids.has(s.id));
 return{c,servers,extra:$("subExtra")?$("subExtra").value:"",format:$("subFormat")?$("subFormat").value:"base64"};}
function generateSub(){const{c,servers,extra,format}=currentSub();
 if(!c){$("subMsg").textContent="⚠️ Add a user first.";return null;}
 if(!servers.length){$("subMsg").textContent="⚠️ Pick at least one server/location.";return null;}
 if(!c.subToken){c.subToken=subTokenNew();save();}
 const out=buildSubscription(c,servers,extra,format);
 $("subOut").textContent=out;
 $("subOut").dataset.filename=c.name.replace(/[^\w-]+/g,"_")+"-sub."+(format==="clash"?"yaml":format==="singbox"?"json":"txt");
 const url=subUrl(c,format);
 $("subUrlOut").textContent=url||"— set Subscription domain in Settings (e.g. sub.example.com), then Generate —";
 $("subQrBox").innerHTML="";
 if(url){try{const qr=qrcode(0,"M");qr.addData(url);qr.make();
   $("subQrBox").innerHTML=qr.createTableTag({cellSize:4,margin:8});}catch(e){log("Sub QR failed: "+(e.message||e),"warn");}}
 $("subMsg").textContent="✅ Subscription generated for "+c.name+" ("+servers.length+" server(s), "+format+"). Host it via Cloudflare Worker / agent / PHP — see docs/domain-cloudflare.md.";
 log("Subscription generated: "+c.name+" ("+format+", "+servers.length+" server(s))");
 return{c,servers,extra,format,out,url};}
function initSubs(){const form=$("subForm");if(!form)return;
 renderSubOptions();
 form.onsubmit=e=>{e.preventDefault();generateSub();};
 $("subCopyBtn").onclick=()=>{const r=generateSub();if(r)copyText(r.out);};
 $("subDownloadBtn").onclick=()=>{const r=generateSub();if(r)download($("subOut").dataset.filename||"subscription.txt",r.out);};
 $("subTokenBtn").onclick=()=>{const c=state.clients.find(x=>x.id===$("subClient").value);
  if(!c)return;c.subToken=subTokenNew();save();log("Subscription token regenerated: "+c.name,"warn");
  toast("🔑 New token — old subscription URL revoked");generateSub();};
 $("subUrlCopyBtn").onclick=()=>{const r=generateSub();if(r&&r.url)copyText(r.url);
  else toast("Set subscription domain in Settings first");};
 $("subKvBtn").onclick=()=>{const r=generateSub();if(r)copyText(subHostingJson(r.c,r.servers,r.extra));};
 const old=$("subLinkBtn");if(old)old.onclick=()=>{switchTab("subs");
  if($("configClient").value)$("subClient").value=$("configClient").value;generateSub();};}
document.addEventListener("DOMContentLoaded",initSubs);

/* ===== v2.2.0: Xray + Sales panel ===== */
const XR_DEFAULT_SNI="www.speedtest.net";
function b64urlBytes(a){return btoa(String.fromCharCode(...a)).replace(/\+/g,"-").replace(/\//g,"_").replace(/=+$/,"");}
function randBytes(n){const a=new Uint8Array(n);
 if(window.crypto&&crypto.getRandomValues)crypto.getRandomValues(a);
 else for(let i=0;i<n;i++)a[i]=Math.floor(Math.random()*256);return a;}
function xrayUuid(){if(window.crypto&&crypto.randomUUID)return crypto.randomUUID();
 const a=randBytes(16);a[6]=(a[6]&0x0f)|0x40;a[8]=(a[8]&0x3f)|0x80;
 const h=[...a].map(x=>x.toString(16).padStart(2,"0")).join("");
 return h.slice(0,8)+"-"+h.slice(8,12)+"-"+h.slice(12,16)+"-"+h.slice(16,20)+"-"+h.slice(20);}
function xrayShortId(){return [...randBytes(4)].map(x=>x.toString(16).padStart(2,"0")).join("");}
function xrayPassword(){return b64urlBytes(randBytes(18));}
async function genRealityKeys(){ /* X25519 keypair, base64url — REALITY format */
 const kp=await crypto.subtle.generateKey({name:"X25519"},true,["deriveBits"]);
 const pub=new Uint8Array(await crypto.subtle.exportKey("raw",kp.publicKey));
 const pkcs8=new Uint8Array(await crypto.subtle.exportKey("pkcs8",kp.privateKey));
 return{publicKey:b64urlBytes(pub),privateKey:b64urlBytes(pkcs8.slice(-32))};}
function xrCleanHost(h){return String(h||"vpn.example.com").trim().replace(/^https?:\/\//,"").split("/")[0].split(":")[0]||"vpn.example.com";}
function buildVlessLink(o){const q=new URLSearchParams({encryption:"none",security:"reality",
  sni:o.sni||XR_DEFAULT_SNI,fp:o.fp||"chrome",pbk:o.pbk||"REPLACE_WITH_REALITY_PUBLIC_KEY",
  sid:o.sid||"",type:"tcp",headerType:"none"});
 if(o.flow)q.set("flow",o.flow);
 return "vless://"+o.uuid+"@"+xrCleanHost(o.host)+":"+(o.port||443)+"?"+q.toString()+"#"+encodeURIComponent(o.remark||"Xray-VLESS");}
function buildVmessLink(o){const j={v:"2",ps:o.remark||"Xray-VMess",add:xrCleanHost(o.host),
  port:String(o.port||443),id:o.uuid,aid:"0",scy:"auto",net:"ws",type:"none",
  host:o.sni||XR_DEFAULT_SNI,path:o.wsPath||"/ws",tls:"tls",sni:o.sni||XR_DEFAULT_SNI,fp:o.fp||"chrome"};
 return "vmess://"+b64utf8(JSON.stringify(j));}
function buildTrojanLink(o){const q=new URLSearchParams({security:"tls",sni:o.sni||XR_DEFAULT_SNI,
  fp:o.fp||"chrome",type:"tcp",headerType:"none"});
 return "trojan://"+encodeURIComponent(o.password||"REPLACE_WITH_PASSWORD")+"@"+xrCleanHost(o.host)+":"+(o.port||443)+"?"+q.toString()+"#"+encodeURIComponent(o.remark||"Xray-Trojan");}
function buildSsLink(o){const user=b64urlBytes(new TextEncoder().encode((o.ssMethod||"2022-blake3-aes-128-gcm")+":"+(o.password||"REPLACE_WITH_PASSWORD")));
 return "ss://"+user+"@"+xrCleanHost(o.host)+":"+(o.port||8388)+"#"+encodeURIComponent(o.remark||"Xray-SS");}
function buildXrayLink(o){return o.protocol==="vmess"?buildVmessLink(o):o.protocol==="trojan"?buildTrojanLink(o):
 o.protocol==="ss"?buildSsLink(o):buildVlessLink(o);}
function buildXrayServerConfig(o){const sni=o.sni||XR_DEFAULT_SNI;
 const inbounds=[{tag:"vless-reality",listen:"0.0.0.0",port:+(o.port||443),protocol:"vless",
  settings:{clients:[{id:o.uuid,email:o.remark||"user",flow:o.flow||"xtls-rprx-vision"}],decryption:"none"},
  streamSettings:{network:"tcp",security:"reality",realitySettings:{show:false,dest:sni+":443",xver:0,
   serverNames:[sni],privateKey:o.privateKey||"REPLACE_WITH_REALITY_PRIVATE_KEY",shortIds:[o.sid||""]}},
  sniffing:{enabled:true,destOverride:["http","tls","quic"]}}];
 if(o.allInbounds){
  inbounds.push({tag:"vmess-ws",listen:"127.0.0.1",port:10001,protocol:"vmess",
   settings:{clients:[{id:o.uuid,alterId:0,email:o.remark||"user"}]},
   streamSettings:{network:"ws",wsSettings:{path:o.wsPath||"/ws"}},sniffing:{enabled:true,destOverride:["http","tls"]}});
  inbounds.push({tag:"trojan",listen:"0.0.0.0",port:8443,protocol:"trojan",
   settings:{clients:[{password:o.password||"REPLACE_WITH_PASSWORD",email:o.remark||"user"}]},
   streamSettings:{network:"tcp",security:"tls",tlsSettings:{serverName:sni,
    certificates:[{certificateFile:"/usr/local/etc/xray/fullchain.pem",keyFile:"/usr/local/etc/xray/privkey.pem"}]}}});
  inbounds.push({tag:"shadowsocks",listen:"0.0.0.0",port:8388,protocol:"shadowsocks",
   settings:{method:o.ssMethod||"2022-blake3-aes-128-gcm",password:o.password||"REPLACE_WITH_PASSWORD",network:"tcp,udp"}});}
 const rules=[];
 if(o.blockPrivate)rules.push({type:"field",ip:["geoip:private"],outboundTag:"block"});
 if(o.blockAds)rules.push({type:"field",domain:["geosite:category-ads-all"],outboundTag:"block"});
 rules.push({type:"field",protocol:["bittorrent"],outboundTag:"block"});
 const cfg={log:{loglevel:"warning"},
  inbounds,outbounds:[{tag:"direct",protocol:"freedom",settings:{domainStrategy:"UseIPv4"}},
   {tag:"block",protocol:"blackhole",settings:{}},{tag:"dns-out",protocol:"dns",settings:{}}],
  routing:{domainStrategy:"IPIfNonMatch",rules}};
 if(o.stats){cfg.api={tag:"api",services:["StatsService","HandlerService","LoggerService"]};
  cfg.stats={};cfg.policy={levels:{"0":{statsUserUplink:true,statsUserDownlink:true}},
   system:{statsInboundUplink:true,statsInboundDownlink:true,statsOutboundUplink:true,statsOutboundDownlink:true}};
  cfg.inbounds.unshift({tag:"api",listen:"127.0.0.1",port:10085,protocol:"dokodemo-door",
   settings:{address:"127.0.0.1"}});
  cfg.routing.rules.unshift({type:"field",inboundTag:["api"],outboundTag:"api"});}
 return JSON.stringify(cfg,null,2)+"\n";}
/* parse extra subscription links (vless/vmess/trojan/ss) for Clash/sing-box */
function parseExtraLinks(extra){const out=[];
 String(extra||"").split(/\r?\n/).map(x=>x.trim()).filter(Boolean).forEach((line,i)=>{
  try{
   if(line.startsWith("vmess://")){const j=JSON.parse(decodeURIComponent(escape(atob(line.slice(8)))));
    out.push({kind:"vmess",name:j.ps||("VMess "+(i+1)),server:j.add,port:+j.port||443,uuid:j.id,
     wsPath:j.path||"/ws",sni:j.sni||j.host||"",tls:j.tls==="tls"});return;}
   const u=new URL(line);const name=decodeURIComponent(u.hash.slice(1))||(u.protocol.replace(":","").toUpperCase()+" "+(i+1));
   if(u.protocol==="vless:")out.push({kind:"vless",name,server:u.hostname,port:+u.port||443,uuid:u.username,
    sni:u.searchParams.get("sni")||"",pbk:u.searchParams.get("pbk")||"",sid:u.searchParams.get("sid")||"",
    fp:u.searchParams.get("fp")||"chrome",flow:u.searchParams.get("flow")||""});
   else if(u.protocol==="trojan:")out.push({kind:"trojan",name,server:u.hostname,port:+u.port||443,
    password:decodeURIComponent(u.username),sni:u.searchParams.get("sni")||""});
   else if(u.protocol==="ss:"){let user=decodeURIComponent(u.username);
    try{user=atob(user.replace(/-/g,"+").replace(/_/g,"/"));}catch(_){}
    const k=user.indexOf(":");
    out.push({kind:"ss",name,server:u.hostname,port:+u.port||8388,
     method:k>0?user.slice(0,k):"aes-256-gcm",password:k>0?user.slice(k+1):user});}
  }catch(_){/* skip unparseable line */}});
 return out;}
function clashProxyYaml(x){const yq=v=>'"'+String(v??"").replace(/\\/g,"\\\\").replace(/"/g,'\\"')+'"';
 if(x.kind==="vless")return["  - name: "+yq(x.name),"    type: vless","    server: "+yq(x.server),
  "    port: "+x.port,"    uuid: "+yq(x.uuid),"    network: tcp","    tls: true","    udp: true",
  x.flow?"    flow: "+yq(x.flow):null,"    servername: "+yq(x.sni),
  "    client-fingerprint: "+yq(x.fp||"chrome"),
  "    reality-opts:","      public-key: "+yq(x.pbk),"      short-id: "+yq(x.sid)].filter(Boolean).join("\n");
 if(x.kind==="vmess")return["  - name: "+yq(x.name),"    type: vmess","    server: "+yq(x.server),
  "    port: "+x.port,"    uuid: "+yq(x.uuid),"    alterId: 0","    cipher: auto","    network: ws",
  "    tls: "+(!!x.tls),"    servername: "+yq(x.sni),"    ws-opts:","      path: "+yq(x.wsPath||"/ws")].join("\n");
 if(x.kind==="trojan")return["  - name: "+yq(x.name),"    type: trojan","    server: "+yq(x.server),
  "    port: "+x.port,"    password: "+yq(x.password),"    sni: "+yq(x.sni),"    udp: true"].join("\n");
 if(x.kind==="ss")return["  - name: "+yq(x.name),"    type: ss","    server: "+yq(x.server),
  "    port: "+x.port,"    cipher: "+yq(x.method),"    password: "+yq(x.password),"    udp: true"].join("\n");
 return"";}
function singboxOutbound(x){
 if(x.kind==="vless")return{type:"vless",tag:x.name,server:x.server,server_port:x.port,uuid:x.uuid,
  flow:x.flow||undefined,tls:{enabled:true,server_name:x.sni,utls:{enabled:true,fingerprint:x.fp||"chrome"},
  reality:{enabled:true,public_key:x.pbk,short_id:x.sid}}};
 if(x.kind==="vmess")return{type:"vmess",tag:x.name,server:x.server,server_port:x.port,uuid:x.uuid,
  security:"auto",transport:{type:"ws",path:x.wsPath||"/ws"},
  tls:x.tls?{enabled:true,server_name:x.sni}:undefined};
 if(x.kind==="trojan")return{type:"trojan",tag:x.name,server:x.server,server_port:x.port,password:x.password,
  tls:{enabled:true,server_name:x.sni}};
 if(x.kind==="ss")return{type:"shadowsocks",tag:x.name,server:x.server,server_port:x.port,
  method:x.method,password:x.password};
 return null;}
let _xrPrivateKey=""; /* memory only, never saved to localStorage */
function xrOptions(){return{protocol:$("xrProtocol").value,remark:$("xrRemark").value.trim()||"Amir-Xray",
 host:$("xrHost").value,port:+$("xrPort").value||443,sni:$("xrSni").value.trim()||XR_DEFAULT_SNI,
 fp:$("xrFp").value,flow:$("xrFlow").value,uuid:$("xrUuid").value.trim(),
 pbk:$("xrPbk").value.trim(),sid:$("xrSid").value.trim(),password:$("xrPass").value.trim(),
 ssMethod:$("xrSsMethod").value,wsPath:$("xrWsPath").value.trim()||"/ws",
 privateKey:_xrPrivateKey,stats:$("xrOptStats").checked,blockPrivate:$("xrOptBlockPrivate").checked,
 blockAds:$("xrOptBlockAds").checked,allInbounds:$("xrOptAllInbounds").checked};}
async function xrGenerate(){
 if(!$("xrUuid").value.trim())$("xrUuid").value=xrayUuid();
 if(!$("xrSid").value.trim())$("xrSid").value=xrayShortId();
 if(!$("xrPass").value.trim())$("xrPass").value=xrayPassword();
 if(!$("xrPbk").value.trim()){try{const k=await genRealityKeys();
   $("xrPbk").value=k.publicKey;_xrPrivateKey=k.privateKey;}
  catch(e){$("xrMsg").textContent="⚠️ X25519 not supported in this browser — run `xray x25519` on the server and paste the public key.";}}
 const o=xrOptions();const link=buildXrayLink(o);const server=buildXrayServerConfig(o);
 $("xrLinkOut").textContent=link;$("xrServerOut").textContent=server;
 $("xrQrBox").innerHTML="";
 try{const qr=qrcode(0,"M");qr.addData(link);qr.make();
  $("xrQrBox").innerHTML=qr.createTableTag({cellSize:4,margin:8});}catch(e){}
 $("xrMsg").textContent="✅ "+o.protocol.toUpperCase()+" link generated (SNI "+o.sni+"). Server config ready for your VPS.";
 log("Xray link generated: "+o.protocol+" SNI "+o.sni);
 return{link,server,o};}
function initXray(){const form=$("xrayForm");if(!form)return;
 if(!$("xrUuid").value)$("xrUuid").value=xrayUuid();
 if(!$("xrSid").value)$("xrSid").value=xrayShortId();
 form.onsubmit=async e=>{e.preventDefault();await xrGenerate();};
 $("xrUuidBtn").onclick=()=>{$("xrUuid").value=xrayUuid();};
 $("xrKeysBtn").onclick=async()=>{try{const k=await genRealityKeys();
   $("xrPbk").value=k.publicKey;_xrPrivateKey=k.privateKey;
   $("xrMsg").textContent="🔑 REALITY keys generated in browser. Private key is only in the server config below — never share it.";
   await xrGenerate();}
  catch(e){$("xrMsg").textContent="⚠️ X25519 unsupported here — use `xray x25519` on the server.";}};
 $("xrCopyLinkBtn").onclick=async()=>copyText((await xrGenerate()).link);
 $("xrDlLinkBtn").onclick=async()=>{const r=await xrGenerate();download("xray-link.txt",r.link+"\n");};
 $("xrCopyServerBtn").onclick=async()=>copyText((await xrGenerate()).server);
 $("xrDlServerBtn").onclick=async()=>{const r=await xrGenerate();download("xray-config.json",r.server,"application/json");};
 $("xrToSubBtn").onclick=async()=>{const r=await xrGenerate();const box=$("subExtra");
  if(box){box.value=(box.value.trim()?box.value.trim()+"\n":"")+r.link;}
  switchTab("subs");toast("➕ Xray link added to Subscription extra links");log("Xray link added to subscription");};
 $("xrProtocol").onchange=()=>{const p=$("xrProtocol").value;
  $("xrPort").value=p==="ss"?8388:443;};}
document.addEventListener("DOMContentLoaded",initXray);

/* ----- Sales ----- */
function defaultPlans(){return[
 {id:"plan-basic",name:"Basic — 1 month",price:99000,currency:"تومان",days:30,traffic:50,devices:1,features:"همه سرورها\nپشتیبانی",active:true},
 {id:"plan-pro",name:"Pro — 1 month",price:149000,currency:"تومان",days:30,traffic:150,devices:2,features:"همه سرورها\nسرور VIP\nپشتیبانی اولویت‌دار",active:true},
 {id:"plan-vip",name:"VIP — 3 months",price:399000,currency:"تومان",days:90,traffic:0,devices:4,features:"حجم نامحدود\nهمه سرورها + VIP\nپشتیبانی ۲۴ ساعته",active:true}];}
function ensureSales(){if(!Array.isArray(state.plans))state.plans=defaultPlans();
 if(!Array.isArray(state.orders))state.orders=[];
 if(!Array.isArray(state.coupons))state.coupons=[];
 if(!Array.isArray(state.resellers))state.resellers=[];}
function couponValid(cp,now){if(!cp)return false;
 if(cp.expiry&&new Date(cp.expiry)<(now||new Date()))return false;
 if(cp.maxUses&&(+cp.used||0)>=+cp.maxUses)return false;return true;}
function orderTotal(plan,coupon){const price=+((plan&&plan.price)||0);
 let discount=0;
 if(coupon&&couponValid(coupon))discount=coupon.type==="percent"?price*(+coupon.value||0)/100:(+coupon.value||0);
 discount=Math.min(discount,price);
 return{price,discount,total:Math.max(0,price-discount)};}
function paidOrders(){return (state.orders||[]).filter(o=>o.status==="paid"||o.status==="active");}
function revenueStats(now){now=now||new Date();const day=864e5;
 const sum=ms=>paidOrders().filter(o=>now-new Date(o.createdAt)<ms)
  .reduce((a,o)=>a+(+o.total||0),0);
 return{today:sum(day),week:sum(7*day),month:sum(30*day),
  orders:paidOrders().length,pending:(state.orders||[]).filter(o=>o.status==="pending").length};}
function trialExpiry(days,now){return new Date((now||new Date()).getTime()+(+days||1)*864e5).toISOString().slice(0,10);}
function fmtMoney(n,cur){return (+n||0).toLocaleString("en-US")+" "+(cur||"");}
function renderSales(){const cards=$("salesCards");if(!cards||!state)return;ensureSales();
 const r=revenueStats();const cur=(state.plans[0]&&state.plans[0].currency)||"تومان";
 cards.innerHTML=[["💰 Today",fmtMoney(r.today,cur)],["📅 This week",fmtMoney(r.week,cur)],
  ["🗓️ This month",fmtMoney(r.month,cur)],["🧾 Paid/active orders",r.orders],
  ["⏳ Pending",r.pending],["📦 Plans",state.plans.length],["🤝 Resellers",state.resellers.length]]
  .map(([l,n])=>`<div class="stat"><b>${esc(n)}</b><span>${esc(l)}</span></div>`).join("");
 /* chart: last 7 days */
 const cv=$("salesChart");if(cv&&cv.getContext){const ctx=cv.getContext("2d");
  const days=[...Array(7)].map((_,i)=>{const d=new Date();d.setDate(d.getDate()-(6-i));
   const key=d.toISOString().slice(0,10);
   return{label:key.slice(5),sum:paidOrders().filter(o=>String(o.createdAt).slice(0,10)===key)
    .reduce((a,o)=>a+(+o.total||0),0)};});
  const max=Math.max(1,...days.map(d=>d.sum));ctx.clearRect(0,0,cv.width,cv.height);
  const dark=document.body.classList.contains("dark");
  ctx.fillStyle=dark?"#e5e7eb":"#111827";ctx.font="12px sans-serif";
  days.forEach((d,i)=>{const bw=cv.width/7,h=(cv.height-40)*d.sum/max;
   ctx.fillStyle="#2563eb";ctx.fillRect(i*bw+12,cv.height-24-h,bw-24,h);
   ctx.fillStyle=dark?"#e5e7eb":"#111827";
   ctx.fillText(d.label,i*bw+14,cv.height-8);
   if(d.sum)ctx.fillText(String(d.sum),i*bw+14,cv.height-30-h);});}
 const top={};paidOrders().forEach(o=>{top[o.planName]=(top[o.planName]||0)+(+o.total||0);});
 const topList=Object.entries(top).sort((a,b)=>b[1]-a[1]).slice(0,3);
 $("salesTopPlans").textContent=topList.length?"🏆 Top plans: "+topList.map(([n,v])=>n+" ("+fmtMoney(v,cur)+")").join(" · "):"No paid orders yet.";
 /* plans */
 $("planList").innerHTML=state.plans.length?state.plans.map(pl=>`<div class="item">
  <h3>${esc(pl.name)} ${pl.active?"":"<span class='badge disabled'>inactive</span>"}</h3>
  <div class="meta">${fmtMoney(pl.price,pl.currency)} · ${pl.days} days · ${+pl.traffic?pl.traffic+" GB":"∞ GB"} · ${pl.devices||0} device(s)</div>
  <div class="meta">${esc(pl.features||"").replace(/\n/g," · ")}</div>
  <div class="row"><button class="btn small" data-edit-plan="${pl.id}">Edit</button>
  <button class="btn small danger" data-del-plan="${pl.id}">Delete</button></div></div>`).join("")
  :'<p class="muted">No plans yet.</p>';
 document.querySelectorAll("[data-edit-plan]").forEach(b=>b.onclick=()=>{const pl=state.plans.find(x=>x.id===b.dataset.editPlan);if(!pl)return;
  $("plId").value=pl.id;$("plName").value=pl.name;$("plPrice").value=pl.price;$("plCurrency").value=pl.currency;
  $("plDays").value=pl.days;$("plTraffic").value=pl.traffic;$("plDevices").value=pl.devices;
  $("plFeatures").value=pl.features||"";$("plActive").checked=!!pl.active;});
 document.querySelectorAll("[data-del-plan]").forEach(b=>b.onclick=()=>{if(confirm("Delete plan?")){
  state.plans=state.plans.filter(x=>x.id!==b.dataset.delPlan);save();renderSales();}});
 /* order form selects */
 const fill=(id,items,empty)=>{const el=$(id);if(!el)return;const cur2=el.value;
  el.innerHTML=(empty?`<option value="">${empty}</option>`:"")+items;
  if(cur2)el.value=cur2;};
 fill("orPlan",state.plans.map(pl=>`<option value="${pl.id}">${esc(pl.name)} — ${fmtMoney(pl.price,pl.currency)}</option>`).join(""));
 fill("orClient",state.clients.map(c=>`<option value="${c.id}">${esc(c.name)}</option>`).join(""),"— none —");
 fill("orCoupon",state.coupons.filter(cp=>couponValid(cp)).map(cp=>`<option value="${cp.id}">${esc(cp.code)} (${cp.type==="percent"?cp.value+"%":cp.value})</option>`).join(""),"— no coupon —");
 fill("orReseller",state.resellers.map(rs=>`<option value="${rs.id}">${esc(rs.name)} (${rs.commission}%)</option>`).join(""),"— direct —");
 updateOrderPreview();
 /* orders */
 const f=$("orderFilter")?$("orderFilter").value:"all";
 const orders=state.orders.filter(o=>f==="all"||o.status===f);
 $("orderList").innerHTML=orders.length?orders.slice().reverse().map(o=>`<div class="item">
  <h3>#${esc(o.id.slice(0,6))} ${esc(o.customer)} <span class="badge ${o.status==="active"||o.status==="paid"?"active":o.status==="pending"?"soon":"disabled"}">${esc(o.status)}</span></h3>
  <div class="meta">${esc(o.planName)} · ${fmtMoney(o.total,o.currency)}${o.discount?" (−"+fmtMoney(o.discount,o.currency)+")":""} · ${esc(o.payment)} · ${esc(String(o.createdAt).slice(0,10))}${o.resellerName?" · 🤝 "+esc(o.resellerName):""}</div>
  <div class="row wrap"><button class="btn small" data-invoice="${o.id}">🧾 Invoice</button>
  <button class="btn small" data-renew="${o.id}">🔄 Renew</button>
  <select data-order-status="${o.id}">${["pending","paid","active","expired","cancelled"].map(st=>`<option ${st===o.status?"selected":""}>${st}</option>`).join("")}</select>
  <button class="btn small danger" data-del-order="${o.id}">Delete</button></div></div>`).join("")
  :'<p class="muted">No orders yet.</p>';
 document.querySelectorAll("[data-order-status]").forEach(sel=>sel.onchange=()=>{
  const o=state.orders.find(x=>x.id===sel.dataset.orderStatus);if(!o)return;
  o.status=sel.value;log("Order "+o.id.slice(0,6)+" → "+o.status);save();renderSales();});
 document.querySelectorAll("[data-del-order]").forEach(b=>b.onclick=()=>{if(confirm("Delete order?")){
  state.orders=state.orders.filter(x=>x.id!==b.dataset.delOrder);save();renderSales();}});
 document.querySelectorAll("[data-invoice]").forEach(b=>b.onclick=()=>printInvoice(b.dataset.invoice));
 document.querySelectorAll("[data-renew]").forEach(b=>b.onclick=()=>renewOrder(b.dataset.renew));
 /* coupons + resellers */
 $("couponList").innerHTML=state.coupons.map(cp=>`<div class="item"><h3>🎟️ ${esc(cp.code)}</h3>
  <div class="meta">${cp.type==="percent"?cp.value+"%":cp.value} · used ${cp.used||0}${cp.maxUses?"/"+cp.maxUses:""}${cp.expiry?" · until "+esc(cp.expiry):""} ${couponValid(cp)?"":"· ⛔ invalid/expired"}</div>
  <button class="btn small danger" data-del-coupon="${cp.id}">Delete</button></div>`).join("");
 document.querySelectorAll("[data-del-coupon]").forEach(b=>b.onclick=()=>{
  state.coupons=state.coupons.filter(x=>x.id!==b.dataset.delCoupon);save();renderSales();});
 $("resellerList").innerHTML=state.resellers.map(rs=>{const mine=state.orders.filter(o=>o.resellerId===rs.id);
  const sales=mine.filter(o=>o.status==="paid"||o.status==="active").reduce((a,o)=>a+(+o.total||0),0);
  return `<div class="item"><h3>🤝 ${esc(rs.name)}</h3>
  <div class="meta">Commission ${rs.commission}% · balance ${fmtMoney(rs.balance,cur)} · ${mine.length} order(s) · sales ${fmtMoney(sales,cur)} · earned ${fmtMoney(sales*(+rs.commission||0)/100,cur)}</div>
  <button class="btn small danger" data-del-reseller="${rs.id}">Delete</button></div>`;}).join("");
 document.querySelectorAll("[data-del-reseller]").forEach(b=>b.onclick=()=>{
  state.resellers=state.resellers.filter(x=>x.id!==b.dataset.delReseller);save();renderSales();});}
function updateOrderPreview(){const el=$("orTotalPreview");if(!el||!state)return;ensureSales();
 const plan=state.plans.find(pl=>pl.id===$("orPlan").value);
 const cp=state.coupons.find(c=>c.id===$("orCoupon").value);
 if(!plan){el.textContent="Add a plan first.";return;}
 const t=orderTotal(plan,cp);
 el.textContent="Total: "+fmtMoney(t.total,plan.currency)+(t.discount?" (was "+fmtMoney(t.price,plan.currency)+", −"+fmtMoney(t.discount,plan.currency)+")":"");}
function createOrder(customer,plan,coupon,reseller,status,payment,clientId){
 const t=orderTotal(plan,coupon);
 const o={id:uid()+uid(),customer,planId:plan.id,planName:plan.name,price:t.price,
  discount:t.discount,total:t.total,currency:plan.currency,couponCode:coupon?coupon.code:"",
  resellerId:reseller?reseller.id:"",resellerName:reseller?reseller.name:"",
  status:status||"pending",payment:payment||"manual",clientId:clientId||"",
  createdAt:new Date().toISOString()};
 state.orders.push(o);
 if(coupon){coupon.used=(+coupon.used||0)+1;}
 if(reseller&&(o.status==="paid"||o.status==="active"))
  reseller.balance=(+reseller.balance||0)+t.total*(+reseller.commission||0)/100;
 return o;}
function renewOrder(id){const o=state.orders.find(x=>x.id===id);if(!o)return;
 const plan=state.plans.find(pl=>pl.id===o.planId)||{id:o.planId,name:o.planName,price:o.price,currency:o.currency,days:30};
 const rs=state.resellers.find(x=>x.id===o.resellerId)||null;
 const no=createOrder(o.customer,plan,null,rs,"paid",o.payment,o.clientId);
 const c=state.clients.find(x=>x.id===o.clientId);
 if(c){const base=c.expiry&&new Date(c.expiry)>new Date()?new Date(c.expiry):new Date();
  c.expiry=new Date(base.getTime()+(+plan.days||30)*864e5).toISOString().slice(0,10);
  c.disabled=false;}
 log("Order renewed: "+o.customer+" ("+plan.name+")");save();render();toast("🔄 Renewed: "+o.customer);}
function printInvoice(id){const o=state.orders.find(x=>x.id===id);if(!o)return;
 const w=window.open("","_blank");if(!w){toast("Popup blocked — allow popups to print");return;}
 w.document.write(`<title>Invoice ${esc(o.id.slice(0,6))}</title>
 <style>body{font-family:sans-serif;max-width:520px;margin:2rem auto}table{width:100%;border-collapse:collapse}td{padding:.4rem;border-bottom:1px solid #ddd}</style>
 <h1>🧾 ${esc(state.settings.panelName||"Secure VPN Panel")}</h1>
 <p>Invoice #${esc(o.id.slice(0,6))} · ${esc(String(o.createdAt).slice(0,10))}</p>
 <table><tr><td>Customer</td><td>${esc(o.customer)}</td></tr>
 <tr><td>Plan</td><td>${esc(o.planName)}</td></tr>
 <tr><td>Price</td><td>${fmtMoney(o.price,o.currency)}</td></tr>
 ${o.discount?`<tr><td>Discount ${esc(o.couponCode)}</td><td>−${fmtMoney(o.discount,o.currency)}</td></tr>`:""}
 <tr><td><b>Total</b></td><td><b>${fmtMoney(o.total,o.currency)}</b></td></tr>
 <tr><td>Status / payment</td><td>${esc(o.status)} / ${esc(o.payment)}</td></tr></table>
 <p>Thank you! / ممنون از خریدت 🙏</p>`);
 w.document.close();w.print();log("Invoice printed: "+o.id.slice(0,6));}
function initSales(){if(!$("planForm"))return;ensureSales();
 $("planForm").onsubmit=e=>{e.preventDefault();ensureSales();
  const data={id:$("plId").value||uid(),name:$("plName").value.trim(),price:+$("plPrice").value||0,
   currency:$("plCurrency").value,days:+$("plDays").value||30,traffic:+$("plTraffic").value||0,
   devices:+$("plDevices").value||0,features:$("plFeatures").value,active:$("plActive").checked};
  const i=state.plans.findIndex(pl=>pl.id===data.id);
  if(i>=0)state.plans[i]=data;else state.plans.push(data);
  log("Plan saved: "+data.name);save();renderSales();toast("📦 Plan saved");e.target.reset();$("plId").value="";};
 $("plCancel").onclick=()=>{$("planForm").reset();$("plId").value="";};
 ["orPlan","orCoupon"].forEach(id=>{if($(id))$(id).onchange=updateOrderPreview;});
 $("orderForm").onsubmit=e=>{e.preventDefault();ensureSales();
  const plan=state.plans.find(pl=>pl.id===$("orPlan").value);
  if(!plan){toast("Add a plan first");return;}
  const cp=state.coupons.find(c=>c.id===$("orCoupon").value)||null;
  const rs=state.resellers.find(x=>x.id===$("orReseller").value)||null;
  const o=createOrder($("orCustomer").value.trim(),plan,cp,rs,$("orStatus").value,$("orPay").value,$("orClient").value);
  log("Order created: "+o.customer+" "+o.planName+" "+fmtMoney(o.total,o.currency));
  save();renderSales();toast("🧾 Order created");};
 if($("orderFilter"))$("orderFilter").onchange=renderSales;
 $("couponForm").onsubmit=e=>{e.preventDefault();ensureSales();
  state.coupons.push({id:uid(),code:$("cpCode").value.trim().toUpperCase(),type:$("cpType").value,
   value:+$("cpValue").value||0,expiry:$("cpExpiry").value,maxUses:+$("cpMax").value||0,used:0});
  log("Coupon saved: "+$("cpCode").value.trim().toUpperCase());save();renderSales();e.target.reset();};
 $("resellerForm").onsubmit=e=>{e.preventDefault();ensureSales();
  state.resellers.push({id:uid(),name:$("rsName").value.trim(),
   commission:+$("rsCommission").value||0,balance:+$("rsBalance").value||0});
  log("Reseller saved: "+$("rsName").value.trim());save();renderSales();e.target.reset();};
 $("trialBtn").onclick=()=>{ensureSales();
  const name=$("trialName").value.trim()||("Trial "+new Date().toISOString().slice(5,10));
  const srv=state.servers[0];
  state.clients.push({id:uid(),name:"🎁 "+name,serverId:srv?srv.id:"",ip:nextIp(),privKey:"",pubKey:"",
   expiry:trialExpiry($("trialDays").value),trafficLimit:+$("trialTraffic").value||1,trafficUsed:0,
   routing:"full",allowedIps:"",disabled:false,plan:"trial",notes:"Free trial"});
  log("Free trial created: "+name+" ("+$("trialDays").value+"d)");
  save();render();toast("🎁 Trial user created — generate its config in Config/Xray tab");};
 renderSales();}
document.addEventListener("DOMContentLoaded",initSales);

/* ===== v2.3.0: Online / VPS Live (server UUID + online config) ===== */
let onlineUsersCache=[],onlineStatusCache={},onlineConfigCache=null,onlineTimer=null;
function onlineDot(st){return st==="online"?"🟢":st==="offline"?"⚪":st==="disabled"?"🔴":"🟡";}
function renderOnlineList(){
  const el=$("onlineList");if(!el)return;
  if(!onlineUsersCache.length){el.innerHTML=`<p class="muted">No online users on the VPS yet — create one above.</p>`;return;}
  el.innerHTML=onlineUsersCache.map(u=>{
    const st=onlineStatusCache[u.uuid]||{};
    const status=st.status||(u.enabled===false||u.expired?"disabled":"unknown");
    return `<div class="item">
    <div><b>${onlineDot(status)} ${esc(u.name||"user")}</b> <span class="meta">${esc(status)}${st.source?" · "+esc(st.source):""}</span></div>
    <div class="meta" dir="ltr">UUID ${esc(u.uuid)}</div>
    <div class="meta">WG ${esc(u.wg_address||"—")} · expiry ${esc(u.expires_at||"—")} · traffic ${esc(u.traffic_limit_gb||0)} GB · last seen ${esc(st.last_seen||u.last_seen||"never")}</div>
    <div class="row wrap">
      <button class="btn small primary" data-online-config="${esc(u.uuid)}">📄 Config + QR</button>
      <button class="btn small" data-online-toggle="${esc(u.uuid)}" data-enabled="${u.enabled===false?"1":"0"}">${u.enabled===false?"Enable":"Disable"}</button>
      <button class="btn small danger" data-online-del="${esc(u.uuid)}">Delete</button>
    </div></div>`;}).join("");
  el.querySelectorAll("[data-online-config]").forEach(b=>b.onclick=()=>loadOnlineConfig(b.dataset.onlineConfig));
  el.querySelectorAll("[data-online-toggle]").forEach(b=>b.onclick=async()=>{
    try{await vpsFetch("/api/online-users/"+encodeURIComponent(b.dataset.onlineToggle),
      {method:"PUT",body:JSON.stringify({enabled:b.dataset.enabled==="1"})});
      toast("Updated on VPS");log("Online user toggled on VPS");refreshOnline();}
    catch(e){$("onlineStatus").textContent="⚠️ "+e.message;log("Online toggle failed: "+e.message,"error");}});
  el.querySelectorAll("[data-online-del]").forEach(b=>b.onclick=async()=>{
    if(!confirm("Delete this online user from the VPS? Their config/subscription will stop working."))return;
    try{await vpsFetch("/api/online-users/"+encodeURIComponent(b.dataset.onlineDel),{method:"DELETE"});
      toast("Deleted from VPS");log("Online user deleted from VPS");refreshOnline();}
    catch(e){$("onlineStatus").textContent="⚠️ "+e.message;log("Online delete failed: "+e.message,"error");}});
}
async function refreshOnline(){
  const st=$("onlineStatus");if(!st)return;
  st.textContent="Connecting to VPS agent…";
  try{
    const [list,online]=await Promise.all([vpsFetch("/api/online-users"),vpsFetch("/api/online")]);
    onlineUsersCache=list.users||[];
    onlineStatusCache={};(online.users||[]).forEach(r=>onlineStatusCache[r.uuid]=r);
    renderOnlineList();
    st.textContent=`✅ Connected — ${onlineUsersCache.length} user(s) on VPS, ${online.online||0} online now.`;
    log("Online users refreshed from VPS: "+onlineUsersCache.length);
  }catch(e){
    st.textContent="⚠️ "+e.message+" (Online tab needs the agent running on your VPS — see docs/online-vps.md)";
    log("Online refresh failed: "+e.message,"error");
  }
}
async function loadOnlineConfig(uid){
  try{
    const cfg=await vpsFetch("/api/online-users/"+encodeURIComponent(uid)+"/config");
    onlineConfigCache=cfg;
    $("onlineConfigCard").hidden=false;
    $("onlineVless").value=cfg.vless_link||"";
    $("onlineWg").value=cfg.wireguard_config||"";
    const base=(vpsCfg().url||"").replace(/\/+$/,"");
    $("onlineConfigMeta").textContent=
      `${cfg.user.name} · UUID ${cfg.uuid} · subscription ${base}${cfg.subscription_path}`+
      (cfg.host_configured?"":" · ⚠️ SVP_PUBLIC_HOST not set on VPS (placeholder host)")+
      (cfg.reality_configured?"":" · ⚠️ SVP_REALITY_PBK not set on VPS (placeholder key)");
    $("onlineQr").innerHTML="";
    try{const qr=qrcode(0,"M");qr.addData(cfg.vless_link);qr.make();
      $("onlineQr").innerHTML=qr.createSvgTag({cellSize:4,margin:8,scalable:true});
      const svg=$("onlineQr").querySelector("svg");if(svg){svg.style.width="220px";svg.style.height="220px";svg.style.background="#fff";}}
    catch(e){$("onlineQr").innerHTML=`<p class="muted">QR unavailable: ${esc(e.message||e)}</p>`;}
    log("Online config loaded from VPS for "+cfg.user.name);
    $("onlineConfigCard").scrollIntoView({behavior:"smooth",block:"start"});
  }catch(e){$("onlineStatus").textContent="⚠️ "+e.message;log("Online config failed: "+e.message,"error");}
}
function initOnline(){
  if(!$("onlineRefreshBtn"))return;
  $("onlineRefreshBtn").onclick=refreshOnline;
  $("onlineUuidBtn").onclick=async()=>{
    try{const r=await vpsFetch("/api/uuid",{method:"POST",body:"{}"});
      $("onlineUuidOut").textContent=r.uuid;copyText(r.uuid);
      log("UUID generated on VPS");}
    catch(e){$("onlineStatus").textContent="⚠️ "+e.message;log("UUID generation failed: "+e.message,"error");}};
  $("onlineCreateForm").onsubmit=async e=>{
    e.preventDefault();
    const body={name:$("onlineName").value.trim(),
      expires_at:$("onlineExpiry").value||"",
      traffic_limit_gb:parseFloat($("onlineTraffic").value)||0};
    if(!body.name){toast("Enter a name");return;}
    try{
      const r=await vpsFetch("/api/online-users",{method:"POST",body:JSON.stringify(body)});
      toast("✅ Created on VPS — UUID "+r.user.uuid);
      log("Online user created on VPS: "+body.name);
      $("onlineName").value="";
      await refreshOnline();
      if(r.config){onlineConfigCache=r.config;loadOnlineConfig(r.user.uuid);}
    }catch(err){$("onlineStatus").textContent="⚠️ "+err.message;
      log("Online create failed: "+err.message,"error");}};
  $("onlineAuto").onchange=e=>{
    clearInterval(onlineTimer);onlineTimer=null;
    if(e.target.checked){onlineTimer=setInterval(()=>{
      const sec=$("tab-online");
      if(sec&&sec.classList.contains("active"))refreshOnline();},15000);
      log("Online auto-refresh on (15s)");}};
  $("onlineCopyVless").onclick=()=>onlineConfigCache&&copyText(onlineConfigCache.vless_link);
  $("onlineCopySub").onclick=()=>onlineConfigCache&&
    copyText((vpsCfg().url||"").replace(/\/+$/,"")+onlineConfigCache.subscription_path);
  $("onlineDlWg").onclick=()=>onlineConfigCache&&
    download((onlineConfigCache.user.name||"user")+".conf",onlineConfigCache.wireguard_config);
  $("onlineDlXray").onclick=()=>onlineConfigCache&&
    download((onlineConfigCache.user.name||"user")+"-xray.json",onlineConfigCache.xray_client_config,"application/json");
}
document.addEventListener("DOMContentLoaded",initOnline);
