<p align="center">
  <img src="assets/banner.svg" alt="Secure VPN Panel" width="100%">
</p>

<h1 align="center">پنل VPN امن</h1>

<p align="center"><strong>🔐 VPN خودت رو زیبا و راحت مدیریت کن — به ۸ زبان 🌍</strong></p>

<p align="center">
  <a href="README.md"><img alt="🇬🇧 English" src="https://img.shields.io/badge/English-2563eb?style=for-the-badge"></a>
  <a href="README.fa.md" style="outline:3px solid #f59e0b;border-radius:6px"><img alt="🇮🇷 فارسی" src="https://img.shields.io/badge/%D9%81%D8%A7%D8%B1%D8%B3%DB%8C-16a34a?style=for-the-badge"></a>
  <a href="README.ar.md"><img alt="🇸🇦 العربية" src="https://img.shields.io/badge/%D8%A7%D9%84%D8%B9%D8%B1%D8%A8%D9%8A%D8%A9-0ea5a4?style=for-the-badge"></a>
  <a href="README.es.md"><img alt="🇪🇸 Español" src="https://img.shields.io/badge/Espa%C3%B1ol-dc2626?style=for-the-badge"></a>
  <a href="README.de.md"><img alt="🇩🇪 Deutsch" src="https://img.shields.io/badge/Deutsch-334155?style=for-the-badge"></a>
  <a href="README.ru.md"><img alt="🇷🇺 Русский" src="https://img.shields.io/badge/%D0%A0%D1%83%D1%81%D1%81%D0%BA%D0%B8%D0%B9-7c3aed?style=for-the-badge"></a>
</p>

<p align="center">
  <img alt="Version 1.2.0" src="https://img.shields.io/badge/version-1.2.0%20Stable-blue?style=for-the-badge">
  <img alt="MIT License" src="https://img.shields.io/badge/license-MIT-green?style=for-the-badge">
  <img alt="8 languages" src="https://img.shields.io/badge/languages-8-orange?style=for-the-badge">
  <img alt="All platforms" src="https://img.shields.io/badge/platforms-Windows%20%7C%20macOS%20%7C%20Linux%20%7C%20Android%20%7C%20iOS-0ea5a4?style=for-the-badge">
  <img alt="Weekly updates" src="https://img.shields.io/badge/updates-weekly-purple?style=for-the-badge">
</p>

<p align="center"><strong>🌐 پنل آنلاین: <a href="https://amirhazbavi14.github.io/secure-vpn-panel/">https://amirhazbavi14.github.io/secure-vpn-panel/</a></strong></p>


پنل مدیریت متن‌باز و چندزبانه برای **سرور VPN خودت**: ساخت کاربران WireGuard، تولید کانفیگ و QR کد، پیگیری تاریخ انقضا و سقف ترافیک و آموزش کامل راه‌اندازی برای همه سیستم‌عامل‌های اصلی.

## ✨ امکانات

| | | |
|---|---|---|
| 📊 | **داشبورد** | آمار کاربران فعال/منقضی/غیرفعال، سرورها و هشدار نزدیک شدن انقضا |
| 👥 | **مدیریت کاربر و سرور** | افزودن، ویرایش، جستجو، فیلتر، یادداشت و شمارش معکوس انقضا |
| 🔑 | **تولید کانفیگ WireGuard** | دانلود `.conf`، دکمه کپی، بخش `[Peer]` سمت سرور و ساخت کلید در مرورگر |
| 📱 | **QR کد آفلاین** | داخل مرورگر خودت ساخته می‌شود؛ بدون CDN و بدون ردیابی |
| 🧭 | **تونل تقسیم‌شده** | مسیرهای داخلی (شبکه ملی) مستقیم و بقیه از VPN |
| 🛡️ | **راهنمای امنیت** | Kill Switch، جلوگیری از نشت DNS/IPv6، فایروال و تعویض کلید |
| 🌍 | **۸ زبان** | انگلیسی (اصلی)، فارسی، عربی، اسپانیایی، آلمانی و روسی |
| 📲 | **قابل نصب مثل اپ** | حالت تیره، چیدمان موبایل، میانبر صفحه‌کلید و کار آفلاین |

## 🖼️ پیش‌نمایش پنل

<p align="center">
  <img src="assets/panel-preview.svg" alt="Secure VPN Panel dashboard preview" width="100%">
</p>

## 🚀 شروع سریع

1. یک **سرور** کوچک لینوکسی بگیر و با [آموزش راه‌اندازی سرور](docs/server-setup.md) WireGuard نصب کن.
2. **پنل را باز کن**: سایت GitHub Pages همین مخزن، یا فایل `index.html` به‌صورت محلی.
3. سرور و کاربر اضافه کن و کانفیگ را دانلود کن یا QR را با اپ WireGuard اسکن کن.
4. بخش `[Peer]` را در `wg0.conf` سرور بچسبان و WireGuard را ری‌استارت کن.

## 📚 مستندات

| | |
|---|---|
| [🖥️ اتصال به VPS](docs/vps-connection.md) | نصب ایجنت بک‌اند، HTTPS و وصل‌کردن پنل به سرور |
| [🚇 تانل‌ها](docs/tunnels.md) | SSH، وایرگارد سرور‌به‌سرور، کلادفلر، FRP و wstunnel |
| [📖 واژه‌نامه](docs/glossary.md) | معنی ساده اصطلاحات |
| [🗺️ نقشه راه](ROADMAP.md) | هر ۲۰۰ قابلیت: انجام‌شده / نیمه‌کاره / نیازمند بک‌اند / برنامه‌ریزی‌شده |
| [راه‌اندازی سرور](docs/server-setup.md) | WireGuard روی VPS، Docker، اسکریپت نصب و مدیریت کاربران |
| [راه‌اندازی کلاینت](docs/client-setup.md) | ویندوز، مک، لینوکس، اندروید، iOS، ChromeOS و روتر OpenWrt |
| [امنیت سرور](docs/security-hardening.md) | فایروال، Kill Switch، نشت DNS/IPv6 و احراز هویت پنل |
| [تونل تقسیم‌شده و شبکه ملی](docs/split-tunneling-national-network.md) | مسیرهای داخلی، تونل هر برنامه و رفع اشکال |
| [پروتکل‌های دیگر](docs/protocols.md) | قالب‌های OpenVPN، Xray/VLESS و Shadowsocks |
| [پرسش‌ها و رفع اشکال](docs/faq-troubleshooting.md) | خطای Handshake، سرعت کم و MTU |

## 💻 سیستم‌عامل‌ها و پروتکل‌ها

| 🖥️ Windows | 🍎 macOS | 🐧 Linux | 🤖 Android | 📱 iOS | 🌐 ChromeOS | 📡 OpenWrt |
|---|---|---|---|---|---|---|
| ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |

**Protocols:** WireGuard ⭐ · OpenVPN · Xray/VLESS · Shadowsocks · IKEv2

## ⚠️ شفاف بگیم

- این پنل به‌تنهایی **اتصال VPN، سرور یا اکانت نمی‌دهد**؛ به سرور/VPS خودت نیاز داری.
- برنامه‌ای **ثابت** است و داده‌ها فقط در مرورگرت می‌مانند. ورود واقعی ندارد؛ پشت احراز هویت درست منتشرش کن و **کلید خصوصی واقعی را هرگز عمومی نکن**.
- انقضا و ترافیک و غیرفعال‌سازی **رکورد پنل** هستند؛ اجرای خودکارشان به بک‌اند روی سرور نیاز دارد.
- هیچ ابزاری دورزدن فیلترینگ، دسترسی تضمینی به شبکه ملی یا امنیت مطلق را تضمین نمی‌کند. قالب‌های [`examples/`](examples/) فقط جای خالی دارند.

## 🗓️ آپدیت هفتگی

این پروژه **هر هفته** آپدیت می‌شود: قابلیت، زبان، آموزش و امنیت بیشتر. تغییرات در [CHANGELOG](CHANGELOG.md) است.

## 🤝 مشارکت و مجوز

[CONTRIBUTING.md](CONTRIBUTING.md) و [SECURITY.md](SECURITY.md) را ببین. مجوز [MIT](LICENSE) است.
