# Solidity — on-chain registry contract

`ServerRegistry.sol` is the registry artifact: a contract cannot run
a VPN (no sockets, no tunnels), so this is the honest on-chain piece —
a public, tamper-evident directory the panel/agent can verify
against.

## What it registers

- **Servers** — id, name, endpoint, port, active flag
  (`addServer`/`updateServer`/`removeServer`/`setServerActive`,
  paginated `listServerIds`).
- **Users** — wallet address, optional off-chain profile hash,
  active flag (`addUser`/`setUserActive`/`setUserProfileHash`).
- **Subscriptions** — keyed by `keccak256(token)` **hash only**:
  user, optional server pin, expiry, quota, revocation
  (`addSubscription`/`revokeSubscription`/`extendSubscription`,
  `isSubscriptionHashValid` for the agent's eth_call check).

Access control: deployer is `owner`; owner manages `admins`;
owner + admins manage the registry. Ownership transfer is two-step
(`transferOwnership` + `acceptOwnership`). Every mutation emits an
event.

## Build / deploy

```bash
# Foundry
forge build --contracts ServerRegistry.sol
# or plain solc
solc --bin --abi ServerRegistry.sol
```

## Security notes

- **Never** put agent tokens, private keys, passwords, or plaintext
  subscription tokens on-chain — contract storage and transaction
  calldata are public forever. Register the token *hash* (computed
  off-chain); the agent hashes the presented `/sub/<token>` locally
  and calls `isSubscriptionHashValid`.
- `isSubscriptionValid(string)` exists for convenience and must only
  ever be called via read-only `eth_call`, never as a transaction.
