# 🗺️ Roadmap — all 200 features

Every feature requested for Secure VPN Panel, with an honest status. New items ship in the **weekly update**; this file is updated each release.

| Status | Meaning |
|---|---|
| ✅ | Done and working |
| 🟡 | Partial / local-only / template or guide |
| 🖥️ | Needs a backend/VPS service to truly work |
| 📅 | Planned |


## 📊 Status summary (v1.1.0)

- ✅ Done: **70**
- 🟡 Partial / local-only / template: **50**
- 🖥️ Needs backend/VPS: **30**
- 📅 Planned: **50**
- **Total: 200**

Not all 200 are fully working yet — that is exactly what this roadmap tracks, and the weekly update keeps moving items to ✅.


## 1–10 · Users & sales

1. ✅ Bulk user creation
2. ✅ Import users from file (CSV)
3. 🟡 Export users (CSV, opens in Excel)
4. 🖥️ Automatic subscription renewal
5. 🟡 Discount / gift codes (local field)
6. 🟡 Sales plans (local)
7. 📅 User wallet
8. 🖥️ Online payment
9. 📅 Invoices & receipts
10. 🖥️ Message users in panel

## 11–20 · Servers & protocols

11. 🟡 Multi-country servers (multiple servers in panel)
12. 🖥️ Automatic best-server selection
13. 🖥️ Server speed test
14. 🖥️ Live server ping
15. 🟡 Server online/offline status (via agent/manual)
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
42. 📅 Windows EXE app
43. 📅 macOS app
44. 📅 Linux app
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
55. ✅ Create users/peers via API (agent)
56. 📅 Event webhooks
57. 📅 Telegram management bot
58. 📅 Telegram sales bot
59. 🖥️ Email expiry alerts
60. 🖥️ SMS expiry alerts

## 61–70 · Stats & monitoring

61. 📅 Daily usage chart
62. 📅 Monthly usage chart
63. 🟡 Live per-user usage (agent counters)
64. 🟡 Live online count (agent peers/handshakes)
65. 📅 World server map
66. 🖥️ Server-full alerts
67. 🖥️ Outage alerts
68. 🟡 Error reporting (activity/audit logs)
69. 📅 Top-users ranking
70. 🟡 Traffic-exhaustion prediction (estimator)

## 71–80 · Languages & appearance

71. ✅ Turkish UI (core strings)
72. ✅ French UI (core strings)
73. 📅 Chinese UI
74. 📅 Hindi UI
75. 📅 Urdu UI
76. ✅ Theme colors
77. ✅ Custom logo (emoji)
78. ✅ Custom panel name
79. 🟡 Auto light/dark (manual toggle today)
80. 📅 More fonts

## 81–90 · Tutorials

81. 📅 Video tutorials
82. 🟡 Step-by-step illustrated guides (docs)
83. ✅ Expanded FAQ
84. 🟡 Automatic troubleshooting (config validation + docs)
85. ✅ Connection test inside panel (VPS test)
86. 🟡 VPS buying guide (docs)
87. ✅ Protocol comparison (docs)
88. ✅ User security education (docs)
89. 📅 Glossary of terms
90. 📅 PDF tutorial

## 91–100 · Special features

91. ✅ Subscription link generator (local)
92. 🟡 Multi-server QR (bundle export today)
93. 📅 One-time configs
94. 🟡 Device limit (field; enforcement needs backend)
95. 🟡 Speed limit (field; enforcement needs backend)
96. 🖥️ Traffic QoS
97. ✅ Gaming low-ping preset
98. 🟡 Night-download preset
99. ✅ Offline panel (PWA)
100. 🟡 Weekly updates with changelog

## 101–110 · Panel power features

101. ✅ Global search (Ctrl+K)
102. ✅ More keyboard shortcuts (1–8, /, d, n, v, Ctrl+K)
103. ✅ All-server config export bundle
104. ✅ Public status page template
105. ✅ Public download page template
106. ✅ AmneziaWG template
107. ✅ Hysteria2 server/client templates
108. ✅ TUIC server template
109. ✅ Trojan server template
110. ✅ VPS backend agent (headline v1.1.0)

## 111–120 · VPS connection

111. ✅ Agent token authentication
112. ✅ Agent rate limiting
113. ✅ Agent audit log
114. ✅ Agent CORS allowlist
115. ✅ Push panel user to VPS as peer
116. ✅ Remove peer from VPS
117. ✅ Live peer traffic counters from VPS
118. ✅ systemd service for agent
119. ✅ HTTPS reverse-proxy guide (Caddy/Nginx)
120. ✅ Agent install script (random token, printed once)

## 121–130 · Config tools

121. ✅ Config validation with helpful errors
122. ✅ In-browser key-pair generation
123. ✅ Local QR generation (no CDN)
124. ✅ Clearly-labeled demo data
125. ✅ Print user card
126. ✅ CIDR/IP helper
127. ✅ Data-usage estimator
128. ✅ Next-free-IP suggestion
129. ✅ Expiry warnings (7 days)
130. ✅ Local activity log

## 131–140 · Project & docs polish

131. ✅ JSON backup/restore
132. ✅ Dark mode
133. ✅ Installable PWA + offline cache
134. ✅ RTL language support
135. ✅ Banner & panel-preview images
136. ✅ README in 6 languages with language buttons
137. ✅ This roadmap (all 200 features)
138. ✅ Changelog
139. ✅ Security policy (SECURITY.md)
140. ✅ Contributing guide

## 141–150 · Server templates & guides

141. ✅ Docker Compose example
142. ✅ WireGuard install script
143. ✅ Split-tunneling docs
144. ✅ National-network docs
145. ✅ Client guides for all major OS
146. ✅ FAQ & troubleshooting
147. ✅ Protocols documentation
148. ✅ Placeholder-only example configs
149. ✅ .gitignore blocking real keys/configs
150. ✅ MIT license

## 151–160 · Backend & business (needs server)

151. 🖥️ Multi-admin roles & permissions
152. 🖥️ User self-service portal
153. 🖥️ Payment gateway integration
154. 🖥️ Telegram bot backend
155. 🖥️ Email notification service
156. 🖥️ SMS notification service
157. 📅 Usage charts from real counters
158. 📅 Server map with live status
159. 🖥️ Automatic failover between servers
160. 🖥️ Load balancing

## 161–170 · Enforcement & hardening

161. 🖥️ Bandwidth shaping
162. 🖥️ Automatic expiry enforcement
163. 🖥️ Automatic traffic-limit enforcement
164. 🖥️ Device-limit enforcement
165. 🖥️ Speed-limit enforcement
166. 🖥️ Simultaneous-online limit
167. 🖥️ Admin IP allowlist
168. 🟡 fail2ban integration (guide today)
169. 🟡 Firewall automation (guide today)
170. 📅 Automatic agent updates

## 171–180 · Agent & API growth

171. 📅 Agent self-update
172. 📅 Multi-VPS dashboard (multiple agents)
173. 📅 Agent auto-discovery
174. 🖥️ Health alerts (down/up)
175. 📅 Uptime history
176. 🟡 Public API docs (backend README today)
177. 📅 OpenAPI specification
178. 📅 CLI management tool
179. 📅 Import from other panels
180. 📅 Export to other panels

## 181–190 · Protocols & network

181. 📅 QR code for subscription bundle
182. 📅 Mobile deep links
183. 🟡 WireGuard obfuscation guide (AmneziaWG template today)
184. 🟡 REALITY guide (Xray template today)
185. 📅 CDN-fronting guide
186. 🟡 Full IPv6 support (docs today)
187. 📅 Dual-stack configs
188. 🟡 DNS-over-HTTPS guide (docs today)
189. 🟡 Ad-block DNS option (per-server DNS today)
190. 📅 Parental controls

## 191–200 · Clients, tests & community

191. 🟡 Per-app split tunneling — Android (guide today)
192. 🟡 Per-app split tunneling — Windows (guide today)
193. ✅ Kill-switch guides per OS
194. 🟡 Leak-test guidance
195. 📅 Built-in speed-test page
196. 📅 Built-in ping-test page
197. 📅 Latency graphs
198. 📅 VPS cost calculator
199. 📅 Migration guide from other panels
200. 📅 Community translations
