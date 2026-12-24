# ✅ Release checklist

**Rule (project owner request): every update changes the MD files.**
No release ships with stale docs. Before pushing any update, check:

- [ ] Version bumped everywhere (panel `assets/app.js`, `sw.js` cache,
      `index.html` JSON-LD, banner, agents, package/csproj/CMake versions,
      README badges) — and the default DNS `1.1.1.1` was NOT touched.
- [ ] `README.md` updated (features, stacks, counts, quick starts).
- [ ] `README.fa.md` updated to match.
- [ ] Other language READMEs (`ar/es/de/ru`) at least version/badge refreshed.
- [ ] `CHANGELOG.md` entry with date and honest notes.
- [ ] `ROADMAP.md` statuses recounted; summary numbers match the items.
- [ ] Stack READMEs updated if their edition changed
      (`backend/`, `backend-node/`, `php/`, `csharp/`, `cpp/`).
- [ ] Tests run: `node --check assets/app.js`, agent live test (401/200),
      C++ compile + smoke test; PHP/C# honestly noted if not compiled.
- [ ] No real tokens, keys, IPs or credentials in the repo.
- [ ] Google verification meta still in `index.html`.
- [ ] Push, then read back key files from GitHub and check the live site:
      https://amirhazbavi14.github.io/secure-vpn-panel/
