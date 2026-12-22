# Contributing

Thanks for helping improve Secure VPN Panel!

- **Bugs / ideas:** open an issue with steps to reproduce (never include real private keys, configs, QR codes or backups).
- **Translations:** UI strings live in `assets/app.js` (`I18N`). English is the source; Persian/Arabic must stay RTL-correct.
- **Code:** plain HTML/CSS/JS, no build step, no external CDN dependencies — the panel must work offline and from `file://` as far as possible.
- **Docs:** placeholders only (`vpn.example.com`, `REPLACE_WITH_...`). No real servers, keys or addresses.
- **Honesty rule:** don't claim features the static panel can't enforce (auto-expiry, real traffic metering, real ping). Mark backend-required items clearly.
- Test your change by opening `index.html`, adding a demo server/user, and generating a config + QR.
