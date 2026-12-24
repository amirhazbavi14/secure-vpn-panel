<p align="center">
  <img src="assets/banner.svg" alt="Secure VPN Panel" width="100%">
</p>

<h1 align="center">Secure VPN Panel</h1>

<p align="center"><strong>🔐 Tu propio VPN, gestionado con estilo — en 6 idiomas 🌍</strong></p>

<p align="center">
  <a href="README.md"><img alt="🇬🇧 English" src="https://img.shields.io/badge/English-2563eb?style=for-the-badge"></a>
  <a href="README.fa.md"><img alt="🇮🇷 فارسی" src="https://img.shields.io/badge/%D9%81%D8%A7%D8%B1%D8%B3%DB%8C-16a34a?style=for-the-badge"></a>
  <a href="README.ar.md"><img alt="🇸🇦 العربية" src="https://img.shields.io/badge/%D8%A7%D9%84%D8%B9%D8%B1%D8%A8%D9%8A%D8%A9-0ea5a4?style=for-the-badge"></a>
  <a href="README.es.md" style="outline:3px solid #f59e0b;border-radius:6px"><img alt="🇪🇸 Español" src="https://img.shields.io/badge/Espa%C3%B1ol-dc2626?style=for-the-badge"></a>
  <a href="README.de.md"><img alt="🇩🇪 Deutsch" src="https://img.shields.io/badge/Deutsch-334155?style=for-the-badge"></a>
  <a href="README.ru.md"><img alt="🇷🇺 Русский" src="https://img.shields.io/badge/%D0%A0%D1%83%D1%81%D1%81%D0%BA%D0%B8%D0%B9-7c3aed?style=for-the-badge"></a>
</p>

<p align="center">
  <img alt="Version 1.1.2" src="https://img.shields.io/badge/version-1.1.2-blue?style=for-the-badge">
  <img alt="MIT License" src="https://img.shields.io/badge/license-MIT-green?style=for-the-badge">
  <img alt="8 languages" src="https://img.shields.io/badge/languages-8-orange?style=for-the-badge">
  <img alt="All platforms" src="https://img.shields.io/badge/platforms-Windows%20%7C%20macOS%20%7C%20Linux%20%7C%20Android%20%7C%20iOS-0ea5a4?style=for-the-badge">
  <img alt="Weekly updates" src="https://img.shields.io/badge/updates-weekly-purple?style=for-the-badge">
</p>

Un panel de gestión multilingüe y de código abierto **para tu propio servidor VPN**: crea usuarios WireGuard, genera configuraciones y códigos QR, controla caducidades y límites de tráfico y sigue tutoriales completos para todos los sistemas operativos principales.

## ✨ Características

| | | |
|---|---|---|
| 📊 | **Panel de control** | Estadísticas de usuarios y servidores y avisos de caducidad cercana |
| 👥 | **Usuarios y servidores** | Añadir, editar, buscar, filtrar, notas y cuenta atrás de caducidad |
| 🔑 | **Generador WireGuard** | Descarga `.conf`, botones de copia, bloque `[Peer]` y claves en el navegador |
| 📱 | **QR sin conexión** | Generado localmente en tu navegador, sin CDN ni rastreo |
| 🧭 | **Túnel dividido** | Rutas locales directas y el resto por la VPN |
| 🛡️ | **Guías de seguridad** | Kill switch, fugas DNS/IPv6, cortafuegos y rotación de claves |
| 🌍 | **6 idiomas** | Inglés (principal), persa, árabe, español, alemán y ruso |
| 📲 | **PWA instalable** | Modo oscuro, diseño móvil, atajos de teclado y uso sin conexión |

## 🖼️ Vista previa del panel

<p align="center">
  <img src="assets/panel-preview.svg" alt="Secure VPN Panel dashboard preview" width="100%">
</p>

## 🚀 Inicio rápido

1. Consigue un **servidor** Linux pequeño e instala WireGuard con el [tutorial del servidor](docs/server-setup.md).
2. **Abre el panel** en GitHub Pages o abre `index.html` localmente.
3. Añade tu servidor y un usuario, descarga el `.conf` o escanea el QR con la app WireGuard.
4. Pega el bloque `[Peer]` en el `wg0.conf` del servidor y reinicia WireGuard.

## 📚 Documentación

| | |
|---|---|
| [Configurar el servidor](docs/server-setup.md) | WireGuard en un VPS, Docker, script de instalación y usuarios |
| [Configurar clientes](docs/client-setup.md) | Windows, macOS, Linux, Android, iOS, ChromeOS y OpenWrt |
| [Seguridad](docs/security-hardening.md) | Cortafuegos, kill switch, fugas DNS/IPv6 y autenticación |
| [Túnel dividido y red nacional](docs/split-tunneling-national-network.md) | Rutas locales, túnel por app y solución de problemas |
| [Otros protocolos](docs/protocols.md) | Plantillas OpenVPN, Xray/VLESS y Shadowsocks |
| [Preguntas frecuentes](docs/faq-troubleshooting.md) | Errores de handshake, velocidad y MTU |

## 💻 Plataformas y protocolos

| 🖥️ Windows | 🍎 macOS | 🐧 Linux | 🤖 Android | 📱 iOS | 🌐 ChromeOS | 📡 OpenWrt |
|---|---|---|---|---|---|---|
| ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |

**Protocols:** WireGuard ⭐ · OpenVPN · Xray/VLESS · Shadowsocks · IKEv2

## ⚠️ Alcance honesto

- Este panel **no proporciona conexión VPN, servidores ni cuentas por sí solo**: necesitas tu propio servidor/VPS.
- Es una app **estática**: los datos quedan en tu navegador y no hay inicio de sesión real; publícala tras autenticación y **nunca publiques claves privadas reales**.
- Caducidad, tráfico y desactivación son **registros del panel**; aplicarlos automáticamente requiere un agente en el servidor.
- Ninguna herramienta garantiza saltar filtros, acceso a la red nacional ni seguridad absoluta. Las plantillas de [`examples/`](examples/) solo tienen marcadores.

## 🗓️ Actualizaciones semanales

Este proyecto se actualiza **cada semana** con funciones, idiomas, guías y mejoras de seguridad. Consulta el [CHANGELOG](CHANGELOG.md).

## 🤝 Contribuir y licencia

Consulta [CONTRIBUTING.md](CONTRIBUTING.md) y [SECURITY.md](SECURITY.md). Licencia [MIT](LICENSE).
