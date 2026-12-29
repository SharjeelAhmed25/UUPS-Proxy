# UUPS Proxy – Solidity Assignment

**Technologies Used:** Solidity, Foundry (Forge), forge-std

## Project Description

This project implements the UUPS (Universal Upgradeable Proxy Standard, ERC-1822) upgrade pattern from scratch, without any external dependencies. A minimal ERC-1967 proxy holds all state and delegatecalls every call to a logic (implementation) contract whose address is stored in the ERC-1967 implementation slot. Unlike the Transparent Proxy pattern, the upgrade function (`upgradeToAndCall`) lives in the logic contract itself, which keeps the proxy small and cheap to deploy. Version 1 of the logic contract (`BoxV1`) is a simple owner-controlled box holding a value; it is initialized through the proxy with a one-time `initialize` function (constructors cannot set proxy state) and only the owner can authorize an upgrade. `BoxV2` inherits the exact same storage layout, adds an `increment` function, and reports version 2 — upgrading the proxy to V2 preserves the stored value and owner while enabling the new feature, all at the same proxy address.

## Key Features

- Minimal `ERC1967Proxy`: stores the implementation in the ERC-1967 slot (`0x360894...2bbc`), delegatecalls all calls via fallback, and optionally runs initialization calldata atomically in the constructor
- `UUPSUpgradeable` base contract with `upgradeToAndCall`, ERC-1822 `proxiableUUID`, `onlyProxy` / `notDelegated` guards, and an `_authorizeUpgrade` hook
- Upgrade safety checks: upgrading to the zero address, an EOA, a non-UUPS contract, or a proxy itself reverts with `InvalidImplementation`
- `Initializable` pattern written manually: `initialize` runs only once through the proxy, and the bare logic contract locks itself in its constructor via `_disableInitializers`
- `BoxV1`: owner-only `setValue`, `getValue`, `version() == 1`, and owner-only upgrade authorization
- `BoxV2`: inherits V1's storage layout, adds `increment()`, `version() == 2`, and keeps the UUPS upgrade function so it can be upgraded further
- Custom errors and events (`Upgraded`, `ValueChanged`, `OwnershipTransferred`, `Initialized`) throughout
- No OpenZeppelin dependency — everything is hand-written and compiles offline with only forge-std

## Project Structure

```
uups-proxy-assignment/
├── foundry.toml
├── src/
│   ├── ERC1967Proxy.sol      # Minimal ERC-1967 proxy (delegatecall fallback)
│   ├── UUPSUpgradeable.sol   # ERC-1822 upgrade logic for implementations
│   ├── Initializable.sol     # One-time initializer pattern
│   ├── BoxV1.sol             # Logic V1: value + owner, initialize, setValue
│   └── BoxV2.sol             # Logic V2: adds increment(), version 2
├── test/
│   └── UUPSProxy.t.sol       # Foundry tests
└── script/
    └── Deploy.s.sol          # Deploys V1 + proxy, then upgrades to V2
```

## Testing

Tested with Foundry. All 14 tests passed, covering initialization through the proxy (owner set, implementation stored in the ERC-1967 slot), initialize-only-once, direct initialization of the logic contract being blocked, zero-implementation proxy deployment reverting, owner/non-owner `setValue` access control with state living in the proxy, upgrading to V2 while preserving storage and enabling `increment`, upgrading with call data, only-owner upgrade authorization, upgrades to the zero address and to a non-UUPS contract reverting, calling `upgradeToAndCall` directly on the logic contract reverting, and `proxiableUUID` behavior on the logic contract vs. through the proxy.

## How to Run

```bash
# Install dependencies
forge install foundry-rs/forge-std

# Run tests
forge test -vv

# Deploy to a local node (deploys V1 behind the proxy, then upgrades to V2)
anvil
forge script script/Deploy.s.sol --rpc-url http://127.0.0.1:8545 --private-key <anvil-private-key> --broadcast
```
