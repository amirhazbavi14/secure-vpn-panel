# Security policy

- **Never** post real private keys, client configs, QR codes, or panel JSON backups in issues, PRs or discussions. If you did, revoke/rotate those keys immediately.
- Report vulnerabilities privately via GitHub Security Advisories on this repository (Security tab → Report a vulnerability) rather than a public issue.
- The panel is a static app with no authentication and browser-local storage by design; see docs/security-hardening.md for safe deployment (behind auth + MFA, HTTPS, encrypted backups).
- Supported version: latest release on the main branch.
