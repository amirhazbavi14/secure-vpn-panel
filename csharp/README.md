# Secure VPN Panel — C# Edition (v2.0.0)

A small **command-line client** for the Secure VPN Panel agent API, plus a
local WireGuard client-config generator. Written in C# for **.NET 8** using
only the base class library (`HttpClient`, `System.Text.Json`) — **no
external NuGet packages**.

> **Honest scope:** this is a CLI/helper, **not a VPN server** and not a
> tunnel by itself. The API commands (`status`, `peers`, `logs`,
> `add-peer`, `remove-peer`) need the panel **agent running on your VPS**
> next to WireGuard — the Python agent in [`../backend/agent.py`](../backend/agent.py)
> or the Node edition — reachable over HTTPS (put it behind a reverse
> proxy; see [`../docs/vps-connection.md`](../docs/vps-connection.md)).
> `gen-config` and `validate-key` work fully offline.

## Build and run

Requires the [.NET 8 SDK](https://dotnet.microsoft.com/download/dotnet/8.0)
(or newer).

```bash
cd csharp
dotnet build
dotnet run -- help
dotnet run -- status
```

### Single-file publish (optional)

```bash
# Windows x64, self-contained single .exe:
dotnet publish -c Release -r win-x64 --self-contained true -p:PublishSingleFile=true

# Linux x64:
dotnet publish -c Release -r linux-x64 --self-contained true -p:PublishSingleFile=true

# macOS (Apple silicon):
dotnet publish -c Release -r osx-arm64 --self-contained true -p:PublishSingleFile=true
```

The published binary lands in `bin/Release/net8.0/<rid>/publish/`.

## Connecting to the agent

| Setting | Environment variable | Flag | Default |
| --- | --- | --- | --- |
| Agent base URL | `SVP_AGENT_URL` | `--url <url>` | `http://127.0.0.1:8787` |
| Agent token | `SVP_AGENT_TOKEN` | `--token <token>` | — (required for API commands) |
| Raw JSON output | — | `--json` | off (human-readable summary) |

```bash
export SVP_AGENT_URL=https://vpn.example.com
export SVP_AGENT_TOKEN=<the-token-your-agent-was-started-with>
dotnet run -- status
```

Prefer the environment variables: flags can leak into shell history and
process listings. The token is **never printed or logged** by this tool.
Requests time out after 15 seconds; errors are explicit (401 = wrong
token, unreachable agent, timeout, rate limit, …).

## Commands

| Command | What it does |
| --- | --- |
| `status` | Agent version, uptime, load average, WireGuard availability, peer table |
| `peers` | Peer list with endpoint, last handshake (e.g. `2m ago`), RX/TX traffic (humanized) |
| `logs` | Recent agent audit-log entries |
| `add-peer <publicKey> <allowedIps> [name]` | Add a peer, e.g. `add-peer <key> 10.8.0.2/32 phone` |
| `remove-peer <publicKey>` | Remove a peer |
| `gen-config [options]` | Write a WireGuard client `.conf` (no options = interactive prompts) |
| `validate-key <key>` | Offline check of a 44-char base64 WireGuard key |
| `version` / `help` | Version / usage |

Public keys are validated client-side (44-char base64, 32 bytes) before
anything is sent. Add `--json` to any API command for the raw JSON
response (full, unshortened keys).

**Exit codes:** `0` success · `1` runtime/API error (including the agent
reporting `applied: error…` despite HTTP 200) · `2` usage error.

### gen-config

Interactive:

```bash
dotnet run -- gen-config
```

Or with arguments:

```bash
dotnet run -- gen-config \
  --name phone \
  --address 10.8.0.2/32 \
  --dns 1.1.1.1 \
  --server-key <serverPublicKey> \
  --endpoint vpn.example.com:51820 \
  --allowed-ips "0.0.0.0/0, ::/0" \
  --keepalive 25
# writes phone.conf
```

Options: `--name`, `--address`, `--dns`, `--server-key` (required),
`--endpoint` (required), `--allowed-ips`, `--keepalive`,
`--private-key`, `--mtu`, `--output`/`-o`, `--force` (overwrite).

Notes:

- Without `--private-key`, the file contains the placeholder
  `REPLACE_WITH_CLIENT_PRIVATE_KEY`. Generate a real key pair with
  `wg genkey | tee private.key | wg pubkey`, put the private key in the
  `.conf`, and add the **public** key as a peer on the server
  (`add-peer <publicKey> 10.8.0.2/32 phone`).
- A `.conf` containing a real private key is a secret: don't share it.
  On Linux/macOS the file is written with owner-only (`600`) permissions.
- Existing files are not overwritten unless you pass `--force`.

## Files

- `SecureVpnPanel.csproj` — .NET 8 console project, version 2.0.0, no
  `PackageReference`s.
- `Program.cs` — the whole CLI in one file.

---

## خلاصه فارسی

این نسخهٔ سی‌شارپ (C#) پنل، یک **ابزار خط فرمان (CLI)** است، نه سرور VPN.
با ایجنت پنل (نسخهٔ پایتون در `backend/agent.py` یا نسخهٔ Node) که روی
VPS شما کنار WireGuard اجرا می‌شود صحبت می‌کند: وضعیت سرور (`status`)،
لیست همتاها و ترافیکشان (`peers`)، لاگ‌ها (`logs`) و اضافه/حذف همتا
(`add-peer` / `remove-peer`). دو دستور `gen-config` (ساخت فایل کانفیگ
کلاینت وایرگارد، تعاملی یا با آرگومان) و `validate-key` (بررسی کلید
۴۴ نویسه‌ای) کاملاً آفلاین کار می‌کنند.

برای اجرا به .NET 8 نیاز دارید:

```bash
cd csharp
dotnet build
export SVP_AGENT_URL=https://vpn.example.com
export SVP_AGENT_TOKEN=<توکن-ایجنت-روی-VPS>
dotnet run -- status
```

توکن هیچ‌وقت چاپ یا لاگ نمی‌شود. بدون ایجنتِ در حال اجرا روی VPS،
دستورهای API کار نمی‌کنند؛ خودِ این برنامه به‌تنهایی تونل VPN نمی‌سازد.
