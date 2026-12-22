<p align="center">
  <img src="assets/banner.svg" alt="Secure VPN Panel" width="100%">
</p>

<h1 align="center">Secure VPN Panel</h1>

<p align="center"><strong>🔐 Dein eigenes VPN, schön verwaltet — in 6 Sprachen 🌍</strong></p>

<p align="center">
  <a href="README.md"><img alt="🇬🇧 English" src="https://img.shields.io/badge/English-2563eb?style=for-the-badge"></a>
  <a href="README.fa.md"><img alt="🇮🇷 فارسی" src="https://img.shields.io/badge/%D9%81%D8%A7%D8%B1%D8%B3%DB%8C-16a34a?style=for-the-badge"></a>
  <a href="README.ar.md"><img alt="🇸🇦 العربية" src="https://img.shields.io/badge/%D8%A7%D9%84%D8%B9%D8%B1%D8%A8%D9%8A%D8%A9-0ea5a4?style=for-the-badge"></a>
  <a href="README.es.md"><img alt="🇪🇸 Español" src="https://img.shields.io/badge/Espa%C3%B1ol-dc2626?style=for-the-badge"></a>
  <a href="README.de.md" style="outline:3px solid #f59e0b;border-radius:6px"><img alt="🇩🇪 Deutsch" src="https://img.shields.io/badge/Deutsch-334155?style=for-the-badge"></a>
  <a href="README.ru.md"><img alt="🇷🇺 Русский" src="https://img.shields.io/badge/%D0%A0%D1%83%D1%81%D1%81%D0%BA%D0%B8%D0%B9-7c3aed?style=for-the-badge"></a>
</p>

<p align="center">
  <img alt="Version 1.1.1" src="https://img.shields.io/badge/version-1.1.1-blue?style=for-the-badge">
  <img alt="MIT License" src="https://img.shields.io/badge/license-MIT-green?style=for-the-badge">
  <img alt="8 languages" src="https://img.shields.io/badge/languages-8-orange?style=for-the-badge">
  <img alt="All platforms" src="https://img.shields.io/badge/platforms-Windows%20%7C%20macOS%20%7C%20Linux%20%7C%20Android%20%7C%20iOS-0ea5a4?style=for-the-badge">
  <img alt="Weekly updates" src="https://img.shields.io/badge/updates-weekly-purple?style=for-the-badge">
</p>

Ein mehrsprachiges Open-Source-**Verwaltungspanel für deinen eigenen VPN-Server**: WireGuard-Benutzer erstellen, Konfigurationen und QR-Codes erzeugen, Ablaufdaten und Datenlimits verfolgen und vollständige Anleitungen für alle großen Betriebssysteme nutzen.

## ✨ Funktionen

| | | |
|---|---|---|
| 📊 | **Dashboard** | Benutzer- und Serverstatistiken und Warnungen vor bald ablaufenden Konten |
| 👥 | **Benutzer & Server** | Hinzufügen, bearbeiten, suchen, filtern, Notizen und Ablauf-Countdown |
| 🔑 | **WireGuard-Generator** | `.conf`-Download, Kopier-Buttons, `[Peer]`-Block und Schlüssel im Browser |
| 📱 | **QR-Codes offline** | Lokal im Browser erzeugt — kein CDN, kein Tracking |
| 🧭 | **Split-Tunneling** | Inländische Routen direkt, der Rest über das VPN |
| 🛡️ | **Sicherheitsanleitungen** | Kill Switch, DNS-/IPv6-Lecks, Firewall und Schlüsselrotation |
| 🌍 | **6 Sprachen** | Englisch (Hauptsprache), Persisch, Arabisch, Spanisch, Deutsch und Russisch |
| 📲 | **Installierbare PWA** | Dark Mode, mobiles Layout, Tastaturkürzel und Offline-Nutzung |

## 🖼️ Panel-Vorschau

<p align="center">
  <img src="assets/panel-preview.svg" alt="Secure VPN Panel dashboard preview" width="100%">
</p>

## 🚀 Schnellstart

1. Hole dir einen kleinen Linux-**Server** und installiere WireGuard mit der [Server-Anleitung](docs/server-setup.md).
2. **Öffne das Panel** auf GitHub Pages oder öffne `index.html` lokal.
3. Füge Server und Benutzer hinzu, lade die `.conf` herunter oder scanne den QR-Code mit der WireGuard-App.
4. Füge den `[Peer]`-Block in die `wg0.conf` des Servers ein und starte WireGuard neu.

## 📚 Dokumentation

| | |
|---|---|
| [Server einrichten](docs/server-setup.md) | WireGuard auf einem VPS, Docker, Installationsskript und Benutzerverwaltung |
| [Clients einrichten](docs/client-setup.md) | Windows, macOS, Linux, Android, iOS, ChromeOS und OpenWrt |
| [Sicherheit härten](docs/security-hardening.md) | Firewall, Kill Switch, DNS-/IPv6-Lecks und Authentifizierung |
| [Split-Tunneling & nationales Netz](docs/split-tunneling-national-network.md) | Inländische Routen, App-Split-Tunneling und Fehlerbehebung |
| [Weitere Protokolle](docs/protocols.md) | OpenVPN-, Xray/VLESS- und Shadowsocks-Vorlagen |
| [FAQ & Fehlerbehebung](docs/faq-troubleshooting.md) | Handshake-Fehler, Geschwindigkeit und MTU |

## 💻 Plattformen & Protokolle

| 🖥️ Windows | 🍎 macOS | 🐧 Linux | 🤖 Android | 📱 iOS | 🌐 ChromeOS | 📡 OpenWrt |
|---|---|---|---|---|---|---|
| ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |

**Protocols:** WireGuard ⭐ · OpenVPN · Xray/VLESS · Shadowsocks · IKEv2

## ⚠️ Ehrlicher Umfang

- Dieses Panel **liefert selbst keine VPN-Verbindung, Server oder Konten** — du brauchst deinen eigenen Server/VPS.
- Es ist eine **statische Web-App**: Daten bleiben im Browser, es gibt kein echtes Login; stelle es hinter echte Authentifizierung und **veröffentliche nie echte private Schlüssel**.
- Ablauf, Datenvolumen und Deaktivierung sind **Panel-Einträge**; automatisches Durchsetzen braucht einen Backend-Agenten auf dem Server.
- Kein Tool garantiert Filterumgehung, Zugang zum nationalen Netz oder absolute Sicherheit. Vorlagen in [`examples/`](examples/) enthalten nur Platzhalter.

## 🗓️ Wöchentliche Updates

Dieses Projekt wird **jede Woche** aktualisiert: neue Funktionen, Sprachen, Anleitungen und Sicherheitsverbesserungen. Siehe [CHANGELOG](CHANGELOG.md).

## 🤝 Mitwirken & Lizenz

Siehe [CONTRIBUTING.md](CONTRIBUTING.md) und [SECURITY.md](SECURITY.md). Lizenz: [MIT](LICENSE).
