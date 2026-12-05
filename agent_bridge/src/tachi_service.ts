import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { schnorr } from "@noble/curves/secp256k1.js";
import {
  MAX_GAS_PER_EVM_CALL,
  TachiClient,
  buildCallTx,
  evmAddressFromPubKey,
  evmTxHash,
  maxGasFeeSats,
  signEVMTx,
} from "@tachibtc/tachi-sdk-ts";
import {
  type Abi,
  type Hex,
  decodeErrorResult,
  decodeEventLog,
  decodeFunctionResult,
  encodeFunctionData,
} from "viem";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const artifactsDir = path.resolve(__dirname, "../../smart_contracts/artifacts");
const defaultDeploymentsPath = path.resolve(__dirname, "../../smart_contracts/deployments/signet.json");

export const GUARD_CODE_LABELS: Record<number, string> = {
  0: "ALLOWED",
  1: "HUMAN_APPROVAL_REQUIRED",
  2: "VAULT_PAUSED",
  3: "TARGET_NOT_WHITELISTED",
  4: "INVALID_AMOUNT",
  5: "INSUFFICIENT_VAULT_BALANCE",
  6: "EXCEEDS_PER_TX_LIMIT",
  7: "EXCEEDS_DAILY_CAP",
  8: "COOLDOWN_ACTIVE",
  9: "INVALID_DECISION_HASH",
  10: "TARGET_CALL_FAILED",
  11: "PROPOSAL_INVALID",
  12: "INVALID_POLICY",
};

export interface PolicySnapshot {
  deployed: boolean;
  vaultAddress: string;
  poolAddress: string;
  ownerEvm: string;
  agentEvm: string;
  paused: boolean;
  autoExecuteLimit: string;
  perTxLimit: string;
  dailyCap: string;
  cooldownSeconds: string;
  vaultBalanceSats: string;
  dailySpent: string;
  remainingDailyCap: string;
  poolApyBps: string;
  poolTvlSats: string;
}

export interface ExecutionOutcome {
  outcome: "ALLOWED" | "ESCALATED" | "BLOCKED";
  guardCode: number;
  reason: string;
  txHash: string | null;
  explorerUrl: string | null;
  proposalId?: string;
}

function loadAbi(contractName: string): Abi {
  const filePath = path.join(artifactsDir, `${contractName}.json`);
  const parsed = JSON.parse(fs.readFileSync(filePath, "utf8")) as { abi: Abi };
  return parsed.abi;
}

export class TachiVaultService {
  readonly client: TachiClient;
  readonly rpcUrl: string;
  readonly vaultAbi: Abi;
  readonly poolAbi: Abi;
  readonly vaultAddress: string;
  readonly poolAddress: string;

  private readonly ownerPriv: Buffer | null;
  private readonly ownerPub: string;
  private readonly ownerEvm: string;
  private readonly agentPriv: Buffer | null;
  private readonly agentPub: string;
  private readonly agentEvm: string;
  private readonly roleQueues: Record<"owner" | "agent", Promise<unknown>> = {
    owner: Promise.resolve(),
    agent: Promise.resolve(),
  };

  constructor(opts: {
    rpcUrl: string;
    vaultAddress?: string;
    poolAddress?: string;
    ownerPrivateKey?: string;
    agentPrivateKey?: string;
  }) {
    this.rpcUrl = opts.rpcUrl;
    this.client = new TachiClient({ baseUrl: opts.rpcUrl });
    this.vaultAbi = loadAbi("GuardedVault");
    this.poolAbi = loadAbi("MockSignetYieldPool");

    let deployedVault = opts.vaultAddress?.trim() ?? "";
    let deployedPool = opts.poolAddress?.trim() ?? "";
    if ((!deployedVault || !deployedPool) && fs.existsSync(defaultDeploymentsPath)) {
      const dep = JSON.parse(fs.readFileSync(defaultDeploymentsPath, "utf8"));
      deployedVault = deployedVault || dep.contracts?.GuardedVault?.address || "";
      deployedPool = deployedPool || dep.contracts?.MockSignetYieldPool?.address || "";
    }
    this.vaultAddress = deployedVault;
    this.poolAddress = deployedPool;

    const ownerHex = (opts.ownerPrivateKey ?? "").replace(/^0x/, "").trim();
    const agentHex = (opts.agentPrivateKey ?? "").replace(/^0x/, "").trim();

    this.ownerPriv = ownerHex.length === 64 ? Buffer.from(ownerHex, "hex") : null;
    this.ownerPub = this.ownerPriv
      ? Buffer.from(schnorr.getPublicKey(this.ownerPriv)).toString("hex")
      : "";
    this.ownerEvm = this.ownerPub ? evmAddressFromPubKey(this.ownerPub) : "";

    this.agentPriv = agentHex.length === 64 ? Buffer.from(agentHex, "hex") : null;
    this.agentPub = this.agentPriv
      ? Buffer.from(schnorr.getPublicKey(this.agentPriv)).toString("hex")
      : "";
    this.agentEvm = this.agentPub ? evmAddressFromPubKey(this.agentPub) : "";
  }

  isDeployed(): boolean {
    return this.vaultAddress.startsWith("0x") && this.poolAddress.startsWith("0x");
  }

  async getNetworkHealth() {
    const status = await this.withRetry(() => this.client.getStatus());
    const sync = (status as any).sync_info ?? (status as any).result?.sync_info ?? {};
    const node = (status as any).node_info ?? (status as any).result?.node_info ?? {};
    return {
      network: node.network ?? "tachi-signet-1",
      latestBlockHeight: Number(sync.latest_block_height ?? 0),
      deployed: this.isDeployed(),
      vaultAddress: this.vaultAddress,
      poolAddress: this.poolAddress,
      ownerEvm: this.ownerEvm,
      agentEvm: this.agentEvm,
    };
  }

  async getPolicySnapshot(): Promise<PolicySnapshot> {
    if (!this.isDeployed()) {
      return {
        deployed: false,
        vaultAddress: "",
        poolAddress: "",
        ownerEvm: this.ownerEvm,
        agentEvm: this.agentEvm,
        paused: false,
        autoExecuteLimit: "20000",
        perTxLimit: "50000",
        dailyCap: "100000",
        cooldownSeconds: "30",
        vaultBalanceSats: "0",
        dailySpent: "0",
        remainingDailyCap: "0",
        poolApyBps: "650",
        poolTvlSats: "0",
      };
    }

    const [
      paused,
      autoExecuteLimit,
      perTxLimit,
      dailyCap,
      cooldownSeconds,
      vaultBalanceSats,
      dailySpent,
      remainingDailyCap,
      poolMetrics,
    ] = await Promise.all([
      this.readContract<boolean>(this.vaultAddress, this.vaultAbi, "paused"),
      this.readContract<bigint>(this.vaultAddress, this.vaultAbi, "autoExecuteLimit"),
      this.readContract<bigint>(this.vaultAddress, this.vaultAbi, "perTxLimit"),
      this.readContract<bigint>(this.vaultAddress, this.vaultAbi, "dailyCap"),
      this.readContract<bigint>(this.vaultAddress, this.vaultAbi, "cooldownSeconds"),
      this.readContract<bigint>(this.vaultAddress, this.vaultAbi, "vaultBalanceSats"),
      this.readContract<bigint>(this.vaultAddress, this.vaultAbi, "dailySpent"),
      this.readContract<bigint>(this.vaultAddress, this.vaultAbi, "getRemainingDailyCap"),
      this.readContract<[bigint, bigint, bigint]>(this.poolAddress, this.poolAbi, "getPoolMetrics"),
    ]);

    return {
      deployed: true,
      vaultAddress: this.vaultAddress,
      poolAddress: this.poolAddress,
      ownerEvm: this.ownerEvm,
      agentEvm: this.agentEvm,
      paused,
      autoExecuteLimit: autoExecuteLimit.toString(),
      perTxLimit: perTxLimit.toString(),
      dailyCap: dailyCap.toString(),
      cooldownSeconds: cooldownSeconds.toString(),
      vaultBalanceSats: vaultBalanceSats.toString(),
      dailySpent: dailySpent.toString(),
      remainingDailyCap: remainingDailyCap.toString(),
      poolApyBps: poolMetrics[0].toString(),
      poolTvlSats: poolMetrics[1].toString(),
    };
  }

  async simulateVaultAction(target: string, amountSats: bigint) {
    if (!this.isDeployed()) {
      throw new Error("Contracts are not deployed on Tachi Signet yet. Run deploy:signet first.");
    }
    const [allowed, needsEscalation, code] = await this.readContract<[boolean, boolean, number]>(
      this.vaultAddress,
      this.vaultAbi,
      "simulateCheck",
      [target, amountSats],
    );
    return {
      allowed,
      needsEscalation,
      guardCode: Number(code),
      reason: GUARD_CODE_LABELS[Number(code)] ?? `CODE_${code}`,
    };
  }

  encodePoolDeposit(amountSats: bigint): Hex {
    return encodeFunctionData({
      abi: this.poolAbi,
      functionName: "deposit",
      args: [this.vaultAddress as Hex, amountSats],
    });
  }

  async updatePolicy(params: {
    autoExecuteLimit: bigint;
    perTxLimit: bigint;
    dailyCap: bigint;
    cooldownSeconds: bigint;
  }) {
    const data = encodeFunctionData({
      abi: this.vaultAbi,
      functionName: "updatePolicy",
      args: [params.autoExecuteLimit, params.perTxLimit, params.dailyCap, params.cooldownSeconds],
    });
    return this.broadcastCall("owner", this.vaultAddress, data, false);
  }

  async setPaused(paused: boolean) {
    const data = encodeFunctionData({
      abi: this.vaultAbi,
      functionName: "setPaused",
      args: [paused],
    });
    return this.broadcastCall("owner", this.vaultAddress, data, false);
  }

  async executeOrEscalateAgentAction(params: {
    target: string;
    amountSats: bigint;
    data: Hex;
    decisionHash: Hex;
  }): Promise<ExecutionOutcome> {
    const sim = await this.simulateVaultAction(params.target, params.amountSats);

    if (sim.allowed) {
      const calldata = encodeFunctionData({
        abi: this.vaultAbi,
        functionName: "executeWithGuard",
        args: [params.target as Hex, params.amountSats, params.data, params.decisionHash],
      });
      const res = await this.broadcastCall("agent", this.vaultAddress, calldata, false);
      return {
        outcome: "ALLOWED",
        guardCode: 0,
        reason: "ALLOWED",
        txHash: res.txHash,
        explorerUrl: `https://signet.tachibtcscan.com/tx/${res.txHash}`,
      };
    }

    if (sim.needsEscalation) {
      const calldata = encodeFunctionData({
        abi: this.vaultAbi,
        functionName: "proposeEscalatedAction",
        args: [params.target as Hex, params.amountSats, params.data, params.decisionHash],
      });
      const res = await this.broadcastCall("agent", this.vaultAddress, calldata, false);
      let proposalId = "0";
      for (const log of res.receipt.logs ?? []) {
        try {
          const decoded = decodeEventLog({
            abi: this.vaultAbi,
            data: log.data as Hex,
            topics: log.topics as [Hex, ...Hex[]],
          });
          if (decoded.eventName === "ActionEscalated") {
            proposalId = String((decoded.args as any).proposalId);
          }
        } catch {
          // ignore non-matching logs
        }
      }
      return {
        outcome: "ESCALATED",
        guardCode: sim.guardCode,
        reason: sim.reason,
        txHash: res.txHash,
        explorerUrl: `https://signet.tachibtcscan.com/tx/${res.txHash}`,
        proposalId,
      };
    }

    // Hard blocked: broadcast with fixed gasLimit so a real Reverted tx appears on Signet Explorer
    const calldata = encodeFunctionData({
      abi: this.vaultAbi,
      functionName: "executeWithGuard",
      args: [params.target as Hex, params.amountSats, params.data, params.decisionHash],
    });
    const res = await this.broadcastCall("agent", this.vaultAddress, calldata, true);
    return {
      outcome: "BLOCKED",
      guardCode: sim.guardCode,
      reason: sim.reason,
      txHash: res.txHash,
      explorerUrl: `https://signet.tachibtcscan.com/tx/${res.txHash}`,
    };
  }

  async resolveProposal(proposalId: bigint, approve: boolean, data: Hex) {
    const calldata = approve
      ? encodeFunctionData({
          abi: this.vaultAbi,
          functionName: "approveProposal",
          args: [proposalId, data],
        })
      : encodeFunctionData({
          abi: this.vaultAbi,
          functionName: "rejectProposal",
          args: [proposalId],
        });
    const res = await this.broadcastCall("owner", this.vaultAddress, calldata, false);
    return {
      txHash: res.txHash,
      explorerUrl: `https://signet.tachibtcscan.com/tx/${res.txHash}`,
    };
  }

  private async withRetry<T>(fn: () => Promise<T>, attempts = 2, delayMs = 350): Promise<T> {
    let lastError: unknown;
    for (let i = 0; i < attempts; i++) {
      try {
        return await fn();
      } catch (err) {
        lastError = err;
        if (i + 1 < attempts) {
          await new Promise((r) => setTimeout(r, delayMs));
        }
      }
    }
    throw lastError;
  }

  private enqueueRole<T>(role: "owner" | "agent", fn: () => Promise<T>): Promise<T> {
    const run = this.roleQueues[role].then(fn, fn);
    this.roleQueues[role] = run.catch(() => undefined);
    return run;
  }

  private async readContract<T>(to: string, abi: Abi, functionName: string, args: unknown[] = []): Promise<T> {
    const data = encodeFunctionData({ abi, functionName, args });
    const res = await this.withRetry(() => this.client.evmCall({ to, data }));
    if (res.status !== 1) {
      throw new Error(`evmCall ${functionName} failed: ${res.error}`);
    }
    return decodeFunctionResult({
      abi,
      functionName,
      data: res.return_data as Hex,
    }) as T;
  }

  private async broadcastCall(
    role: "owner" | "agent",
    to: string,
    data: Hex,
    allowRevertBroadcast: boolean,
  ) {
    return this.enqueueRole(role, async () => {
      const priv = role === "owner" ? this.ownerPriv : this.agentPriv;
      const pubKey = role === "owner" ? this.ownerPub : this.agentPub;
      const evmAddr = role === "owner" ? this.ownerEvm : this.agentEvm;
      if (!priv || !pubKey) {
        throw new Error(`Missing ${role.toUpperCase()}_PRIVATE_KEY in configuration.`);
      }

      let gasLimit = 220_000n;
      const sim = await this.withRetry(() => this.client.evmCall({ from: evmAddr, to, data }));
      if (sim.status === 1) {
        const est = BigInt(Math.ceil(sim.gas_used * 1.25));
        gasLimit = est > MAX_GAS_PER_EVM_CALL ? MAX_GAS_PER_EVM_CALL : est;
      } else if (!allowRevertBroadcast) {
        let decodedReason = sim.error || "Execution reverted";
        if (sim.return_data && sim.return_data.length >= 10) {
          try {
            const decoded = decodeErrorResult({
              abi: this.vaultAbi,
              data: sim.return_data as Hex,
            });
            decodedReason = `${decoded.errorName}(${(decoded.args ?? []).join(",")})`;
          } catch {
            // keep sim.error
          }
        }
        throw new Error(decodedReason);
      }

      const { vtxos } = await this.withRetry(() => this.client.getAddressVtxos(pubKey));
      const coins = vtxos.filter((v) => !v.spent && !v.locked);
      const total = coins.reduce((sum, v) => sum + BigInt(v.amount), 0n);
      const maxFee = maxGasFeeSats({ gasLimit, gasPrice: 1n });
      if (total <= maxFee) {
        throw new Error(`${role} account has insufficient VTXOs (${total} sats <= ${maxFee} sats fee).`);
      }

      const tx = await signEVMTx(
        buildCallTx({
          inputs: coins.map((v) => v.id),
          outputs: [{ owner: pubKey, amount: total - maxFee }],
          pubKey,
          nonce: await this.withRetry(() => this.client.getEvmNonce(pubKey)),
          gasLimit,
          to,
          data,
        }),
        (sigHash) => schnorr.sign(sigHash, priv),
      );

      const sent = (await this.client.sendEvmTx(tx)) as { result: { code: number; log: string } };
      if (sent.result.code !== 0) {
        throw new Error(`Tachi mempool rejected tx: ${sent.result.log}`);
      }

      const txHash = await evmTxHash(tx);
      const receipt = await this.waitForReceipt(txHash);
      if (receipt.status !== 1 && !allowRevertBroadcast) {
        throw new Error(`Transaction reverted on Signet: ${receipt.error}`);
      }
      return { txHash, receipt };
    });
  }

  private async waitForReceipt(hash: string) {
    for (let i = 0; i < 60; i++) {
      try {
        return await this.client.getEvmReceipt(hash);
      } catch {
        await new Promise((r) => setTimeout(r, 1000));
      }
    }
    throw new Error(`No receipt for ${hash} after 60s`);
  }
}
