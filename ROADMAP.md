# 🗺️ Roadmap — all 200 features

Every feature requested for Secure VPN Panel, with an honest status. New items ship in the **weekly update**; this file is updated each release.

| Status | Meaning |
|---|---|
| ✅ | Done and working |
| 🟡 | Partial / local-only / template or guide |
| 🖥️ | Needs a backend/VPS service to truly work |
| 📅 | Planned |


## 📊 Status summary (v2.5.0 Python-first graphical + Node CLI + offline AI log doctor — Cloudflare 50 users, NetworkHome, 35 tunnels, auto-update)

- ✅ Done: **37**
- 🟡 Partial / local-only / template: **79**
- 🖥️ Needs backend/VPS: **34**
- 📅 Planned: **50**
- **Total: 200**

Not all 200 are fully working yet — that is exactly what this roadmap tracks, and the weekly update keeps moving items to ✅.


## 1–10 · Users & sales

1. ✅ Bulk user creation
2. ✅ Import users from file (CSV)
3. 🟡 Export users (CSV, opens in Excel)
4. 🖥️ Automatic subscription renewal
5. ✅ Discount / gift codes (coupons: %/fixed, expiry, usage count, applied to orders)
6. ✅ Sales plans (full plan management: price/currency/days/traffic/devices)
7. 📅 User wallet
8. 🖥️ Online payment
9. 🟡 Invoices & receipts (printable invoice per order; official tax invoice needs backend)
10. 🖥️ Message users in panel

## 11–20 · Servers & protocols

11. 🟡 Multi-country servers (51-location picker with flag/region, filter/sort; needs a VPS per country)
12. 🖥️ Automatic best-server selection
13. 🖥️ Server speed test
14. 🖥️ Live server ping
15. ✅ Server online/offline status (agent status + Online/VPS Live tab, v2.5.0)
16. 🟡 Hysteria2 (template)
17. 🟡 TUIC (template)
18. 🟡 Trojan (template)
19. 🟡 VMess (Xray docs/templates)
20. 🟡 Shadowsocks 2022 (template)

## 21–30 · Security

21. 🖥️ Admin two-factor login
22. 🟡 Strong-password enforcement (agent token length)
23. 🟡 Lockout / rate limiting (agent)
24. 🟡 Admin audit log (agent)
25. 🖥️ Multiple admins & roles
26. 📅 Encrypted backups
27. 📅 Automatic key rotation
28. 🟡 DNS leak warnings (docs)
29. 🟡 IPv6 leak warnings (docs)
30. 🟡 Automatic kill switch (per-OS guides)

## 31–40 · National network / split tunneling

31. 🟡 Ready domestic-site list (docs/examples)
32. 📅 Auto-updated domestic IP ranges
33. 🟡 Separate banking routing (split-tunnel guides)
34. 🟡 Separate gaming routing (preset + split)
35. 🟡 Separate streaming routing (split-tunnel guides)
36. 🟡 Separate domestic/foreign DNS (per-server DNS)
37. 🟡 National-network-only mode (split config)
38. ✅ Foreign-only mode (full tunnel)
39. 📅 Test domestic site reachability
40. 📅 Per-site route report

## 41–50 · Apps for every OS

41. 📅 Android APK app
42. 🟡 Windows app (C# CLI publishes to .exe; no GUI yet)
43. 🟡 macOS app (C# CLI + C++ helper build; no GUI yet)
44. 🟡 Linux app (C# CLI + C++ helper; no GUI yet)
45. ✅ iOS setup guide
46. 📅 Browser extension
47. 📅 Android TV app
48. ✅ Router install (OpenWrt guide)
49. 🟡 Raspberry Pi version (Linux/Docker docs)
50. 🟡 One-click Docker version (compose example)

## 51–60 · Automation

51. ✅ One-command server + agent install scripts
52. 🟡 Automatic server updates (guide)
53. 🖥️ Daily automatic backups
54. 🟡 One-click restore (panel JSON restore)
55. ✅ Create users/peers via API (agent; v2.5.0 online users with server-generated UUID)
56. 📅 Event webhooks
57. 📅 Telegram management bot
58. 📅 Telegram sales bot
59. 🖥️ Email expiry alerts
60. 🖥️ SMS expiry alerts

## 61–70 · Stats & monitoring

61. 📅 Daily usage chart
62. 📅 Monthly usage chart
63. 🟡 Live per-user usage (agent counters)
64. ✅ Live online count (v2.5.0 /api/online: Xray stats proxy / WireGuard handshake / heartbeat, honest unknown)
65. 🟡 World server map (location picker + region filter today; visual map planned)
66. 🖥️ Server-full alerts
67. 🖥️ Outage alerts
68. ✅ Error reporting (Logs & errors tab: capture, filter, search, export; self-check)
69. 📅 Top-users ranking
70. 🟡 Traffic-exhaustion prediction (estimator)

## 71–80 · Languages & appearance

71. ✅ Turkish UI (core strings)
72. ✅ French UI (core strings)
73. ✅ Chinese UI (core strings)
74. ✅ Hindi UI (core strings)
75. ✅ Urdu UI (core strings, RTL)
76. ✅ Theme colors
77. ✅ Custom logo (emoji)
78. ✅ Custom panel name
79. ✅ Auto light/dark (follow system + manual override)
80. 📅 More fonts

## 81–90 · Tutorials

81. 📅 Video tutorials
82. 🟡 Step-by-step illustrated guides (docs)
83. ✅ Expanded FAQ
84. 🟡 Automatic troubleshooting (config validation, self-check/health panel, error log + docs)
85. ✅ Connection test inside panel (VPS test)
86. 🟡 VPS buying guide (docs)
87. ✅ Protocol comparison (docs)
88. ✅ User security education (docs)
89. ✅ Glossary of terms (docs/glossary.md)
90. 📅 PDF tutorial

## 91–100 · Special features

91. ✅ Subscription links (base64/Clash/sing-box/plain, secret token, QR, Worker/agent/PHP hosting)
92. 🟡 Multi-server QR (bundle export today)
93. 🟡 One-time configs (panel flag + config note; revoke on server after use)
94. 🟡 Device limit (field; enforcement needs backend)
95. 🟡 Speed limit (field; enforcement needs backend)
96. 🖥️ Traffic QoS
97. ✅ Gaming low-ping preset
98. 🟡 Night-download preset
99. ✅ Offline panel (PWA)
100. 🟡 Weekly updates with changelog

## 101–110 · Smart features (هوشمندسازی)

101. 🖥️ Automatic best-protocol recommendation (پیشنهاد بهترین پروتکل خودکار)
102. 📅 AI outage-cause diagnosis (تشخیص علت قطعی با هوش مصنوعی)
103. 🖥️ In-panel support chat (چت پشتیبانی داخل پنل)
104. 📅 Automatic message translation (ترجمه خودکار پیام‌ها)
105. 🖥️ Daily report summary (خلاصه گزارش روزانه)
106. 🖥️ Suspicious user-behavior alerts (هشدار رفتار مشکوک کاربر)
107. 📅 Server congestion prediction (پیش‌بینی شلوغی سرور)
108. 📅 Time-based server selection (انتخاب سرور بر اساس ساعت)
109. 🟡 Automatic MTU tuning (MTU setting + guide today) (تنظیم خودکار MTU)
110. 📅 Automatic speed optimization (بهینه‌سازی خودکار سرعت)

## 111–120 · Network quality (کیفیت شبکه)

111. 🖥️ Ping test for all servers (تست پینگ همه سرورها)
112. 🖥️ Jitter & packet-loss test (تست جیتر و پکت‌لاس)
113. 📅 Connection-quality chart (نمودار کیفیت اتصال)
114. 📅 Seamless server switching (تعویض سرور بدون قطعی)
115. 📅 Simultaneous dual-server connection (اتصال هم‌زمان دو سرور)
116. 📅 Multi-connection bonding (باندینگ چند اینترنت)
117. 📅 Wi-Fi/data priority (اولویت وای‌فای/دیتا)
118. 🟡 Weak-internet mode (presets + MTU guide today) (حالت اینترنت ضعیف)
119. 📅 Traffic compression (فشرده‌سازی ترافیک)
120. 🟡 Fast DNS cache (per-server DNS settings today) (کش DNS سریع)

## 121–130 · Protocols & resilience (پروتکل و پایداری)

121. 🟡 WireGuard over TCP (guide/template level) (WireGuard روی TCP)
122. 🟡 OpenVPN on port 443 (template) (OpenVPN روی 443)
123. 🟡 Xray with REALITY (panel link+server-config generator, default SNI www.speedtest.net, install script; running it needs your VPS) (Xray با REALITY)
124. 🟡 Shadowsocks with plugin (template) (Shadowsocks با پلاگین)
125. 🟡 AmneziaWG (template) (AmneziaWG)
126. 🟡 IKEv2 with certificate (docs/template) (IKEv2 با گواهی)
127. 📅 SSTP for Windows (SSTP برای ویندوز)
128. 🟡 Legacy L2TP/IPsec (docs notes) (L2TP/IPsec قدیمی)
129. ✅ SSH emergency tunnel (Tunnel builder: SOCKS/local/remote + autossh)
130. 📅 Emergency mode when everything is down (حالت اضطراری وقتی همه قطع‌اند)

## 131–140 · Business (کسب‌وکار)

131. 🟡 Reseller system (local resellers, balance, per-reseller orders/sales; real accounts need backend) (نمایندگی فروش)
132. 🟡 Reseller commission (% per reseller, auto-credited on paid orders, local) (کمیسیون نماینده)
133. ✅ Revenue report (today/week/month, top plans — from recorded orders) (گزارش درآمد)
134. ✅ Sales chart (last-7-days revenue chart drawn locally) (نمودار فروش)
135. 📅 Referral code (کد معرف)
136. 📅 Invite-a-friend gift (هدیه دعوت دوست)
137. 🟡 Family subscription (local plans today) (اشتراک خانوادگی)
138. 🟡 Organization subscription (local plans today) (اشتراک سازمانی)
139. 🟡 Per-country pricing (local plans/servers today) (قیمت متفاوت هر کشور)
140. 🖥️ Tax & official invoicing (مالیات و صورت‌حساب رسمی)

## 141–150 · User experience (تجربه کاربر)

141. 🟡 User page with personal link (templates/customer.html + subscription token; live data needs backend) (صفحه کاربر با لینک شخصی)
142. 🟡 User usage view (agent counters / subscription today) (مشاهده مصرف توسط کاربر)
143. 🟡 Self-service renewal by the user (customer template renewal request + panel renew flow; auto-activation needs payment backend) (تمدید توسط خود کاربر)
144. 🖥️ Support tickets (تیکت پشتیبانی)
145. 📅 In-app notifications (اعلان داخل اپ)
146. 🟡 Guest trial mode (demo data today) (حالت مهمان آزمایشی)
147. ✅ Limited free trial (trial generator: short expiry + small traffic) (تست رایگان محدود)
148. 🟡 Interactive quick-start guide (docs/help today) (راهنمای شروع سریع تعاملی)
149. ✅ Global panel search (Ctrl+K) (جستجوی سراسری پنل)
150. ✅ More keyboard shortcuts (میانبرهای بیشتر کیبورد)

## 151–160 · Developer (توسعه‌دهنده)

151. ✅ Full REST API (agent CRUD: peers + online users/UUID/config/online/heartbeat/subscription, docs/api.md) (API کامل REST)
152. 🖥️ Separate API key per admin (کلید API جدا برای هر مدیر)
153. 🟡 API documentation (docs/api.md; OpenAPI file planned) (مستندات Swagger)
154. 📅 Python SDK (SDK پایتون)
155. 📅 JavaScript SDK (SDK جاوااسکریپت)
156. 🟡 Server-management CLI (C# CLI + C++ svp-tool; C# not yet compiled in CI) (CLI مدیریت سرور)
157. 📅 WordPress sales plugin (افزونه وردپرس فروش)
158. 📅 WHMCS integration (اتصال به WHMCS)
159. 🟡 Import from other panels (CSV/JSON import today) (ایمپورت از پنل‌های دیگر)
160. ✅ Standard export of all configs (خروجی استاندارد همه کانفیگ‌ها)

## 161–170 · Reliability & backup (پایداری و بکاپ)

161. 🖥️ Cloud backup (بکاپ روی فضای ابری)
162. 🖥️ Backup to a second server (بکاپ روی سرور دوم)
163. 🟡 Restore on a new server (JSON restore + scripts today) (بازیابی در سرور جدید)
164. 🖥️ Automatic failover server (سرور جایگزین خودکار)
165. 🖥️ External uptime monitoring (مانیتورینگ بیرونی آپتایم)
166. 🖥️ Telegram outage alerts (هشدار تلگرامی قطعی)
167. 🟡 Central logs for all servers (panel + agent logs today) (لاگ مرکزی همه سرورها)
168. 📅 Settings versioning (نسخه‌بندی تنظیمات)
169. 🟡 Rollback to previous version (Git history today) (برگشت به نسخه قبل)
170. 🟡 Post-update health test (agent health endpoint today) (تست سلامت بعد از آپدیت)

## 171–180 · Privacy (حریم خصوصی)

171. 🟡 No-log mode (docs/guidance today) (حالت بدون لاگ)
172. 📅 Automatic old-log deletion (حذف خودکار لاگ قدیمی)
173. 📅 Encryption of user data at rest (رمزنگاری اطلاعات کاربر)
174. 🖥️ Passkey login (ورود با Passkey)
175. 🖥️ Google login (ورود با گوگل)
176. 📅 Fingerprint panel lock (قفل پنل با اثر انگشت)
177. 🖥️ Active admin sessions (جلسه‌های فعال مدیر)
178. 🖥️ Log out of all devices (خروج از همه دستگاه‌ها)
179. 🟡 Admin IP allowlist (firewall/CORS guidance today) (لیست IPهای مجاز مدیر)
180. 🖥️ New-country login alerts (هشدار ورود از کشور جدید)

## 181–190 · Service integrations (اتصال به سرویس‌ها)

181. 🟡 Cloudflare integration (Worker + KV subscription hosting, DNS/Tunnel guide; needs Amir's Cloudflare account/domain) (اتصال Cloudflare)
182. 🟡 Custom panel domain (panel settings + GitHub Pages/Cloudflare DNS guide; needs Amir's domain) (دامنه اختصاصی پنل)
183. 🟡 Automatic SSL certificate (Cloudflare Full (Strict) + Caddy guides) (گواهی SSL خودکار)
184. 🟡 GitHub update connection (repo + weekly updates today) (اتصال GitHub برای آپدیت)
185. 📅 Automatic Release publishing (انتشار خودکار Release)
186. 📅 Direct APK download from panel (دانلود مستقیم APK از پنل)
187. 📅 Direct EXE download from panel (دانلود مستقیم EXE از پنل)
188. 🟡 Public download page (template) (صفحه دانلود عمومی)
189. 🟡 Public server-status page (template) (صفحه وضعیت عمومی سرورها)
190. 📅 New-server request form (فرم درخواست سرور جدید)

## 191–200 · Future (آینده)

191. 📅 Unified desktop version (نسخه دسکتاپ یکپارچه)
192. 📅 Android quick-connect widget (ویجت اندروید اتصال سریع)
193. 🟡 One-click connect from QR (QR generation today) (اتصال با یک کلیک از QR)
194. 🟡 Temporary config share link (subscription generator today) (اشتراک‌گذاری کانفیگ با لینک موقت)
195. 🟡 Multi-country travel mode (travel bundle export with checklist) (حالت مسافرتی چندکشوره)
196. 🟡 Separate profile per device (device profile field + device limit) (پروفایل جدا برای هر دستگاه)
197. 🟡 Scheduled VPN on/off (schedule reminder fields in config; set in client app) (زمان‌بندی روشن/خاموش VPN)
198. 📅 Automatic rules per Wi-Fi network (قانون خودکار برای هر وای‌فای)
199. 🖥️ Weekly admin email report (گزارش هفتگی ایمیلی مدیر)
200. 📅 Panel plugin marketplace (بازار افزونه‌های پنل)
