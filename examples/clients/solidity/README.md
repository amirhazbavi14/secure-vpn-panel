# Solidity example: ServerRegistry

**This is a registry, not a VPN.** A smart contract cannot open sockets,
tunnel traffic, or run WireGuard. `ServerRegistry.sol` is the closest
honest artifact: a public, tamper-evident on-chain directory where the
owner publishes the panel's servers (name, endpoint host, port,
active flag), and any client can read the list from the chain instead
of trusting a web page. The actual VPN still runs on your VPS with the
agent, exactly as in the other examples.

Never put agent tokens, private keys, or passwords in the contract:
everything on-chain is public forever. Endpoints and ports only.

## What the contract does

- `addServer(id, name, endpoint, port)` - owner only, emits `ServerAdded`.
- `removeServer(id)` - owner only, emits `ServerRemoved`.
- `setActive(id, bool)` - owner only, for maintenance windows.
- `getServer(id)`, `isRegistered(id)`, `serverCount()`, `listIds()` - public reads.
- `transferOwnership(newOwner)` - owner only.

`id` is any unique `bytes32`, e.g. `keccak256("frankfurt-1")`.

## Compile

With Foundry:

```sh
forge build   # or: solc --bin --abi ServerRegistry.sol
```

With plain solc (0.8.20+):

```sh
solc --optimize --bin --abi ServerRegistry.sol -o build/
```

Then deploy with your usual tool (Foundry `forge create`, Hardhat, or
Remix - paste the file in and deploy; the deployer becomes `owner`).
Try it on a testnet first; deployment and each write cost gas, reads
are free.

> Untested: no `solc`/Foundry was available in the environment this
> example was written in, so it has not been compiled here.
