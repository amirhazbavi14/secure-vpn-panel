# MATLAB — complete client + config/subscription tools

MATLAB can do HTTP, so this folder is both: a complete agent client
(`status.m`) and the offline generator/validator functions.

## Client

```matlab
setenv('SVP_AGENT_URL', 'http://127.0.0.1:8787');  % default
setenv('SVP_AGENT_TOKEN', '<agent token>');         % never printed
status('health')
status('status')            % also 'peers', 'logs'
status('add-peer', pubkey, '10.8.0.2/32', 'phone')
status('remove-peer', pubkey)
status('sub', subToken, 'clash')   % 'plain' (default) | 'clash' | 'singbox'
status('--help')
```

Return code: `0` ok, `1` request/HTTP failure, `2` usage error.
Batch: `matlab -batch "exit(status('health'))"`.
Uses `matlab.net.http` (R2016b+); pretty JSON output needs R2021a+
(`jsonencode` PrettyPrint). No toolboxes.

## Offline functions

| File | Purpose |
|---|---|
| `wg_config.m` | Generate a WireGuard client config from a struct (validated; errors list every problem) |
| `validate_wg_config.m` | Validate config text or a `.conf` file → struct with `isValid`, `errors`, `warnings`, `peers` |
| `validate_cidr.m` | IPv4/IPv6 CIDR check + prefix/hosts info |
| `subscription_body.m` | Build a `/sub/<token>` body from share links: `plain` (base64), `clash`/`singbox` skeletons with links recorded |

```matlab
cfg = wg_config(struct('PrivateKey', priv, 'Address', '10.8.0.2/32', ...
    'PublicKey', serverPub, 'Endpoint', 'vpn.example.com:51820', ...
    'AllowedIPs', '0.0.0.0/0, ::/0', 'DNS', '1.1.1.1'));
report = validate_wg_config(cfg);   % report.isValid == true
body = subscription_body({'vless://...', 'trojan://...'}, 'plain');
```
