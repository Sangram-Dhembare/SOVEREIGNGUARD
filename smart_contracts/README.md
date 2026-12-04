# Smart Contracts (`Tachi Signet / SatVM`)

Solidity contracts compiled for `evmVersion: "cancun"` (`solc ^0.8.39`) under Tachi's `1,000,000` gas-per-call limit, with BIP-340 Schnorr transaction signing and VTXO gas settlement via `@tachibtc/tachi-sdk-ts`.

---

## Network Configuration

- **Network:** Tachi Bitcoin Signet (`tachi-signet-1`)
- **RPC Base URL:** `https://rpc-signet.tachibtc.com`
- **Chain ID:** `0x54434849`
- **Explorer:** [signet.tachibtcscan.com](https://signet.tachibtcscan.com/)
- **Faucet:** [faucet.tachibtc.com/signet](https://faucet.tachibtc.com/signet)

---

## Contracts

### `GuardedVault.sol`
Enforces deterministic policy boundaries between the AI agent key and owner custody:
- **Owner Controls (`onlyOwner`):** `updatePolicy`, `setTargetWhitelist`, `setPaused`, `setAgent`, `approveProposal`, `rejectProposal`.
- **Agent Execution (`onlyAgent`):**
  - `executeWithGuard(target, amountSats, data, decisionHash)` verifies pause status, target allowlist, cooldown interval, `perTxLimit`, `dailyCap`, and `autoExecuteLimit`, then records `decisionHash` in `attestedDecisions` and invokes the target.
  - `proposeEscalatedAction(target, amountSats, data, decisionHash)` queues Tier-2 transactions (`autoExecuteLimit < amount <= perTxLimit`) for owner co-sign.
- **Read Views:** `simulateCheck(target, amountSats)` returns `(allowed, needsEscalation, guardCode)` for pre-flight checks before spending VTXO gas.

### `MockSignetYieldPool.sol`
Minimal Signet yield vault (`deposit`, `withdraw`, `getPoolMetrics`) whitelisted in `GuardedVault` for testing compliant rebalances and APY queries.

---

## Scripts & Tests

```bash
npm install
npm run compile       # Compiles to artifacts/*.json (cancun EVM target)
npm test              # Runs @ethereumjs/evm Cancun unit test suite
npm run wallet:init   # Checks Signet VTXO funding and EVM addresses
npm run deploy:signet # Deploys contracts and writes deployments/signet.json
```

---

## Current Signet Deployment (`deployments/signet.json`)

| Contract | Deployed Address | Deployment Tx Hash | Explorer |
| :--- | :--- | :--- | :--- |
| `MockSignetYieldPool` | `0x34e434530c0eb23f4917572b092877c0da3c6733` | `b73e733a0cb9399319b59dcb11c20499ea7cdd1b6ab42011150bca059bee5622` | [View](https://signet.tachibtcscan.com/tx/b73e733a0cb9399319b59dcb11c20499ea7cdd1b6ab42011150bca059bee5622) |
| `GuardedVault` | `0xbed5ac131e4f2c07cc3545cba4c619a0e7486fe5` | `9f494231fabf9280e95d70dd6a57afb06a243be3e8ae8f3583007832e131271f` | [View](https://signet.tachibtcscan.com/tx/9f494231fabf9280e95d70dd6a57afb06a243be3e8ae8f3583007832e131271f) |
| **Allowlist + Agent Fund** | — | `852ce9833fc19123fff440f1e1f8f7696b5f3088d1363c1f007ac3950a8f9c8d` | [View](https://signet.tachibtcscan.com/tx/852ce9833fc19123fff440f1e1f8f7696b5f3088d1363c1f007ac3950a8f9c8d) |
