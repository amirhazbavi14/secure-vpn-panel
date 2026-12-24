# 📦 Install on every operating system + VPS

Secure VPN Panel v2.5.1. English main, Persian summary at the end.
The panel needs **Python 3.9+** (GUI + CLI) and optionally **Node.js 18+**
(twin CLI) and **Git** (download + auto-update). No pip packages.

> Honest scope: the panel alone does not provide a VPN. A real connection
> needs your own VPS (section 8). Never publish real tokens/keys.

## 1. Windows 10/11 (one command)

Open **PowerShell** and run:

```powershell
irm https://raw.githubusercontent.com/amirhazbavi14/secure-vpn-panel/main/install.ps1 | iex
```

It installs Git/Python/Node with winget if missing **or broken**, downloads
the panel to `%USERPROFILE%\secure-vpn-panel`, creates **Desktop + Start
Menu** shortcuts, sets a daily auto-update task and launches the graphical
panel. Run it again any time to update/repair.

**`python312.dll was not found` fix (v2.5.1):** that popup meant the old
shortcut pointed at a broken or Microsoft-Store-stub `pythonw.exe`. The new
installer finds the real Python via the `py` launcher, verifies
`import tkinter`, repairs Python with `winget --force` when broken, and pins
shortcuts to the verified `pythonw.exe` full path. Just rerun the command
above (delete the old Desktop shortcut first if the popup persists). Manual
fallback: uninstall Python in **Settings → Apps**, install Python 3.12 from
<https://www.python.org/downloads/> keeping **tcl/tk** and **py launcher**
checked, then rerun the command.

Terminal after install:

```powershell
cd $env:USERPROFILE\secure-vpn-panel
python panel.py help
node panel-cli.js help
```

## 2. macOS

```bash
# Install Homebrew first if needed: https://brew.sh
brew install python@3.12 node git python-tk@3.12
git clone https://github.com/amirhazbavi14/secure-vpn-panel.git
cd secure-vpn-panel
python3 panel.py          # graphical app
python3 panel.py help     # terminal commands
node panel-cli.js help    # Node.js twin CLI
```

Update later: `git pull --ff-only` inside the folder.

## 3. Linux — Ubuntu / Debian

```bash
sudo apt update
sudo apt install -y python3 python3-tk nodejs git
git clone https://github.com/amirhazbavi14/secure-vpn-panel.git
cd secure-vpn-panel
python3 panel.py
```

## 4. Linux — Fedora / RHEL

```bash
sudo dnf install -y python3 python3-tkinter nodejs git
git clone https://github.com/amirhazbavi14/secure-vpn-panel.git
cd secure-vpn-panel
python3 panel.py
```

## 5. Linux — Arch / Manjaro

```bash
sudo pacman -S --needed python tk nodejs git
git clone https://github.com/amirhazbavi14/secure-vpn-panel.git
cd secure-vpn-panel
python3 panel.py
```

## 6. Android (Termux, CLI mode)

Install **Termux** (F-Droid version recommended), then:

```bash
pkg update && pkg install -y python nodejs git
git clone https://github.com/amirhazbavi14/secure-vpn-panel.git
cd secure-vpn-panel
python panel.py help
node panel-cli.js help
```

No graphical window on Android — the full CLI works (users, VLESS,
Cloudflare 50, NetworkHome, 35 tunnels, AI log doctor). For a phone GUI use
the panel on your computer/VPS and import configs into v2rayNG/Hiddify.

## 7. iOS / iPadOS and ChromeOS

- **iOS:** Apple does not allow running Python GUI apps like this. Use the
  panel on Windows/macOS/Linux or on your VPS, generate the VLESS/subscription
  link there, and import it into Streisand/Hiddify on the iPhone.
- **ChromeOS:** enable **Linux development environment**, then follow the
  Ubuntu/Debian steps (section 3) inside the Linux terminal; the graphical
  panel opens as a Linux app window.

## 8. VPS install (Ubuntu/Debian, one command)

SSH into your VPS as root and run:

```bash
curl -fsSL https://raw.githubusercontent.com/amirhazbavi14/secure-vpn-panel/main/install-vps.sh | bash
```

With Xray too and your domain preset:

```bash
curl -fsSL https://raw.githubusercontent.com/amirhazbavi14/secure-vpn-panel/main/install-vps.sh | SVP_WITH_XRAY=1 SVP_PUBLIC_HOST=vpn.example.com bash
```

It installs Python3+Node+Git, clones the panel to `/opt/secure-vpn-panel`,
runs the backend agent as the **`svp-agent`** systemd service on
`127.0.0.1:8787`, prints the **agent token once** (save it), adds the
`svp-panel` CLI command and a daily auto-update timer. Rerunning updates the
code and keeps your token/settings.

After install:

1. Edit `/etc/secure-vpn-panel/agent.env`: set `SVP_PUBLIC_HOST` to your
   domain/IP and `SVP_REALITY_PBK` / `SVP_REALITY_SID` from your Xray server,
   then `systemctl restart svp-agent`.
2. Put **HTTPS** in front of the agent (Caddy/Nginx → `127.0.0.1:8787`).
   Never open port **8787** to the internet; open **443/tcp** for Xray
   (and **51820/udp** if you use WireGuard).
3. In the panel **VPS tab** enter `https://your-domain` + the agent token,
   test the connection, then create online users in the Online tab.
4. CLI on the VPS: `svp-panel help` or `node /opt/secure-vpn-panel/panel-cli.js help`.
5. Logs: `journalctl -u svp-agent -n 50`.

## 9. Docker (any OS with Docker)

```bash
git clone https://github.com/amirhazbavi14/secure-vpn-panel.git
cd secure-vpn-panel
docker run --rm -it -v "$PWD:/panel" -w /panel python:3.12-slim python panel.py help
docker run --rm -it -v "$PWD:/panel" -w /panel node:20-slim node panel-cli.js help
```

The graphical app needs a real desktop; in Docker use the CLI commands.

---

## 🇮🇷 خلاصه فارسی

- **ویندوز:** دستور تک‌خطی بخش ۱ در PowerShell. خطای `python312.dll` با
  اجرای دوباره همان دستور رفع می‌شود؛ نصب‌کننده پایتون خراب را تعمیر و
  میانبر دسکتاپ را به مسیر واقعی پایتون وصل می‌کند.
- **مک:** `brew install python@3.12 node git python-tk@3.12` بعد کلون و
  `python3 panel.py`.
- **لینوکس:** اوبونتو/دبیان `apt`، فدورا `dnf`، آرچ `pacman` (بخش‌های ۳ تا ۵).
- **اندروید:** با Termux فقط حالت ترمینالی کار می‌کند.
- **آیفون:** برنامه گرافیکی اجرا نمی‌شود؛ کانفیگ را از کامپیوتر/VPS بگیر و
  در Streisand/Hiddify وارد کن.
- **VPS:** دستور تک‌خطی بخش ۸ روی سرور اوبونتو/دبیان؛ توکن ایجنت یک بار
  نمایش داده می‌شود، حتماً ذخیره‌اش کن. ایجنت را پشت HTTPS بگذار و پورت
  8787 را به اینترنت باز نکن؛ برای Xray پورت 443 را باز کن.
