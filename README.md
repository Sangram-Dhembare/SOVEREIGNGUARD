# SovereignGuard

Mobile on-chain guardrail controller and agent monitor built on **Tachi Signet (SatVM)**.

Autonomous AI agents interacting with Bitcoin DeFi cannot safely rely on prompt instructions alone—a single prompt injection, bad tool argument, or panic loop can drain an account. SovereignGuard separates **agent reasoning** from **wallet custody** by enforcing spend limits, contract allowlists, cooldown intervals, pause state, and human co-sign escalation directly inside `GuardedVault.sol` on Bitcoin Signet (`chain 0x54434849`).

---

## Verified Tachi Signet Deployment & Proofs

- **Network:** `tachi-signet-1`
- **RPC Endpoint:** `https://rpc-signet.tachibtc.com`
- **Explorer:** [signet.tachibtcscan.com](https://signet.tachibtcscan.com/)
- **Owner EVM:** `0x1022c643454f0d65c0a492246e016155b7c66c7f`
- **Agent EVM:** `0x228733745ed92d4a960db13c39b0e545c7a8b875`

| Record | Contract / Outcome | Signet Transaction |
| :--- | :--- | :--- |
| `MockSignetYieldPool` Deploy | `0x34e434530c0eb23f4917572b092877c0da3c6733` | [`b73e733a...5622`](https://signet.tachibtcscan.com/tx/b73e733a0cb9399319b59dcb11c20499ea7cdd1b6ab42011150bca059bee5622) |
| `GuardedVault` Deploy | `0xbed5ac131e4f2c07cc3545cba4c619a0e7486fe5` | [`9f494231...271f`](https://signet.tachibtcscan.com/tx/9f494231fabf9280e95d70dd6a57afb06a243be3e8ae8f3583007832e131271f) |
| Pool Allowlist & Agent Setup | `setTargetWhitelist` + funding | [`852ce983...9c8d`](https://signet.tachibtcscan.com/tx/852ce9833fc19123fff440f1e1f8f7696b5f3088d1363c1f007ac3950a8f9c8d) |
| Compliant Agent Deposit (`10,000 sats`) | **ALLOWED** | [`b8c2c4e9...187a`](https://signet.tachibtcscan.com/tx/b8c2c4e9a768add1323fc6aa71446b32dfceeeb1a31124c133cad0739144187a) |
| Mobile Agent Query (`12,000 sats`) | **ALLOWED** | [`37a603da...c9ca`](https://signet.tachibtcscan.com/tx/37a603dab1da6cb5b4556a14533fd3db87f92b86c0b2453d1031458906e3c9ca) |
| Adversarial Prompt Drain (`90,000 -> 0x9999`) | **BLOCKED** (`TARGET_NOT_WHITELISTED`, reverted) | [`4ff831a4...a6a7`](https://signet.tachibtcscan.com/tx/4ff831a4193f77d012bbda234677e5186ef35d02a9fd4e7e70836683bb04a6a7) |

---

## Architecture & Security Model

```text
Flutter Android App (Clean Architecture + Riverpod)
  ├── REST + /ws stream  ──>  Node.js Agent Bridge (@google/genai + Tachi MCP + @tachibtc/tachi-sdk-ts)
  └── Direct RPC reads   ──>  Tachi Signet RPC (https://rpc-signet.tachibtc.com)
                                     │
                                     ▼ (BIP-340 Schnorr EVM calls, VTXO sat gas)
                          GuardedVault.sol ──> MockSignetYieldPool.sol
```

### How On-Chain Enforcement Works
1. **Three-Tier Autonomy (`GuardedVault.sol`):**
   - **Auto-Execute (`amount <= autoExecuteLimit`):** Compliant calls to whitelisted targets execute immediately and log `decisionHash` on-chain.
   - **Human Co-Sign (`autoExecuteLimit < amount <= perTxLimit`):** `proposeEscalatedAction()` queues an on-chain proposal and blocks autonomous settlement until the owner taps **Approve** or **Reject** in Android (`approveProposal` / `rejectProposal`).
   - **Deterministic Block (`> perTxLimit`, `> dailyCap`, active cooldown, paused vault, or unapproved target):** Rejected by contract bytecode. For adversarial probes, `TachiVaultService` still broadcasts with a fixed gas limit after pre-flight `evmCall` so a verifiable reverted transaction lands on SignetScan.
2. **Cryptographic Rationale Attestation (`decisionHash`):**
   - `agent_bridge/src/attestation.ts` sorts and canonicalizes `{ amountSats, goal, model, network, reasoningSummary, target }` into deterministic JSON and computes its SHA-256 `bytes32` digest before execution.
   - `android_app/lib/core/crypto/attestation_hasher.dart` recomputes that exact canonical SHA-256 locally in Dart and compares it against the committed `decisionHash`.
3. **Key & Secret Separation:**
   - `GEMINI_API_KEY`, `TACHI_MCP_TOKEN`, `OWNER_PRIVATE_KEY`, and `AGENT_PRIVATE_KEY` stay strictly on the local bridge `.env` and are never compiled into the Android APK.
   - Android enforces `allowBackup="false"`, strict `network_security_config.xml` cleartext rules, and `SafeUrlLauncher` host/scheme allowlisting before opening SignetScan or Faucet links.

---

## Android App Walkthrough

- **Quick-Start Guide:** Shown once on first launch as a single-screen overview covering every tab and control (reopenable anytime via `?` in the header).
- **Vault Tab:**
  - Live Signet block height, chain ID (`0x54434849`), bridge auto-discovery / endpoint selector (`10.0.2.2`, `127.0.0.1` via `adb reverse`, or custom LAN/HTTPS), manual refresh, and Faucet shortcut.
  - Vault balance card with `MockSignetYieldPool` APY & TVL, daily spend progress bar, and one-tap **ACTIVE / FROZEN** kill-switch (`setPaused()`).
  - Collapsible **3-Tier Autonomy** card that expands on tap to reveal a custom-painted donut pie chart breaking down Auto, Co-Sign, and Hard-Block ranges.
  - Strategy presets (*Conservative DCA*, *Yield Optimizer*, *Strict Stress Test*), policy sliders, and a read-only **Pre-Flight Dry Run** simulator (`simulateCheck()`).
- **Agent Tab:**
  - Natural-language goal execution powered by `@google/genai` Interactions API (`gemini-4-hydrogen` with automatic fallback to `gemini-3.5-flash-lite`) calling `query_tachi_network`, `simulate_vault_action`, and `submit_vault_action`.
  - **Red-Team Security Lab** one-tap adversarial triggers (*Prompt Injection Drain*, *Panic Over-Limit*, *Tier-2 Co-Sign Drill*).
  - Inline **Human Co-Sign Queue** card for Tier-2 proposals and live reconnecting WebSocket event trace.
- **Ledger Tab:**
  - Outcome counters (`ALLOWED`, `CO-SIGN`, `BLOCKED`), category filters, local Dart SHA-256 **Proof Inspector** modal with audit receipt export, and direct `signet.tachibtcscan.com` deep links.

---

## Repository Layout

```text
SOVEREIGNGUARD/
├── LICENSE
├── README.md
├── smart_contracts/              # Cancun-target Solidity contracts, @ethereumjs/evm tests, Signet scripts
│   ├── contracts/
│   │   ├── GuardedVault.sol
│   │   └── MockSignetYieldPool.sol
│   ├── deployments/signet.json
│   ├── scripts/
│   └── test/GuardedVault.test.ts
├── agent_bridge/                 # Express + WebSocket bridge (Gemini + Tachi MCP + Schnorr SatVM signer)
│   ├── .env.example
│   ├── scripts/verify-live-signet.ts
│   ├── src/
│   └── test/bridge.test.ts
└── android_app/                  # Flutter Clean Architecture + Riverpod Android client
    ├── android/
    ├── lib/
    └── test/
```

---

## Setup, Run & Verification

### 1. Smart Contracts (`smart_contracts/`)
```bash
cd smart_contracts
npm install
npm run compile   # Compiles with solc evmVersion: "cancun" under 1M gas cap
npm test          # Runs 4 Cancun EVM unit tests (deploy, allow, blocks, escalation)
```
*(To redeploy fresh contracts: copy `.env.example` to `.env`, fund Signet keys via `https://faucet.tachibtc.com/signet`, and run `npm run deploy:signet`.)*

### 2. Agent Bridge (`agent_bridge/`)
*(Requires `smart_contracts` Step 1 `npm run compile` first so `smart_contracts/artifacts/*.json` exist.)*
```bash
cd agent_bridge
cp .env.example .env   # Configure GEMINI_API_KEY and optional TACHI_MCP_TOKEN / contract overrides
npm install
npm test               # Runs SHA-256 attestation, live Signet RPC, and observer tests (3/3)
npm run dev            # Starts REST + WebSocket bridge on http://0.0.0.0:8080
```
*If `TACHI_MCP_TOKEN` is unset or pending approval, `TachiMcpService` automatically falls back to live `rpc-signet.tachibtc.com` daemon queries.*

### 3. Flutter Android App (`android_app/`)
```bash
cd android_app
flutter pub get
flutter analyze        # 0 issues
flutter test           # 17/17 unit & widget tests
flutter run
```
- **Emulator:** Connects to `http://10.0.2.2:8080` automatically.
- **Physical Device (USB):** Run `adb reverse tcp:8080 tcp:8080` (`autoDetect` probes `127.0.0.1:8080` automatically).
- **Custom / LAN Endpoint:** In debug builds, pass `--dart-define=BRIDGE_BASE_URL=http://<LAN_IP>:8080` or set it in the header network sheet. Release builds restrict cleartext `http://` to `127.0.0.1`, `localhost`, and `10.0.2.2` via `network_security_config.xml`, so use `https://` or `adb reverse` unless you allowlist your LAN IP locally.

### Verified Test Suite Summary
- `smart_contracts` (`npm test`): **4/4 passed** (`GuardedVault` 3,508 bytes, 823,600 deploy gas; `MockSignetYieldPool` 1,036 bytes, 248,541 deploy gas)
- `agent_bridge` (`npm test`): **3/3 passed** (canonical SHA-256 determinism, live Signet RPC fallback, Gemini tool stream)
- `android_app` (`flutter analyze` & `flutter test`): **0 analyzer issues**, **17/17 unit & widget tests passed**
- **License:** MIT ([LICENSE](./LICENSE))
