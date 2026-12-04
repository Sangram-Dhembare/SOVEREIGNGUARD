import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { schnorr } from "@noble/curves/secp256k1.js";
import {
  MAX_GAS_PER_EVM_CALL,
  TachiClient,
  buildCallTx,
  buildDeployTx,
  evmAddressFromPubKey,
  evmTxHash,
  maxGasFeeSats,
  signEVMTx,
} from "@tachibtc/tachi-sdk-ts";
import { type Abi, type Hex, encodeDeployData, encodeFunctionData } from "viem";
import "dotenv/config";
import { compileContracts } from "./compile.ts";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const rootDir = path.resolve(__dirname, "..");

async function waitForReceipt(client: TachiClient, hash: string) {
  for (let i = 0; i < 60; i++) {
    try {
      return await client.getEvmReceipt(hash);
    } catch {
      await new Promise((r) => setTimeout(r, 1000));
    }
  }
  throw new Error(`Timed out waiting for Signet receipt: ${hash}`);
}

async function main() {
  const rpcUrl = process.env.TACHI_RPC_URL ?? "https://rpc-signet.tachibtc.com";
  const ownerPrivHex = process.env.OWNER_PRIVATE_KEY?.replace(/^0x/, "");
  const agentPrivHex = process.env.AGENT_PRIVATE_KEY?.replace(/^0x/, "");
  if (!ownerPrivHex || !agentPrivHex) {
    throw new Error("Missing OWNER_PRIVATE_KEY or AGENT_PRIVATE_KEY in .env (run `npm run wallet:init`).");
  }

  const client = new TachiClient({ baseUrl: rpcUrl });
  const ownerPriv = Buffer.from(ownerPrivHex, "hex");
  const ownerPub = Buffer.from(schnorr.getPublicKey(ownerPriv)).toString("hex");
  const ownerEvm = evmAddressFromPubKey(ownerPub);
  const agentPub = Buffer.from(schnorr.getPublicKey(Buffer.from(agentPrivHex, "hex"))).toString("hex");
  const agentEvm = evmAddressFromPubKey(agentPub);
  const signer = (sigHash: Uint8Array) => schnorr.sign(sigHash, ownerPriv);

  async function spendable() {
    const { vtxos } = await client.getAddressVtxos(ownerPub);
    const coins = vtxos.filter((v) => !v.spent && !v.locked);
    return {
      ids: coins.map((v) => v.id),
      total: coins.reduce((sum, v) => sum + BigInt(v.amount), 0n),
    };
  }

  async function sendEvm(
    txParams: { initCode: Hex } | { to: string; data: Hex },
    extraOutputs: Array<{ owner: string; amount: bigint }> = [],
  ) {
    const sim = await client.evmCall(
      "initCode" in txParams
        ? { from: ownerEvm, data: txParams.initCode, gas: 1_000_000 }
        : { from: ownerEvm, to: txParams.to, data: txParams.data, gas: 1_000_000 },
    );
    if (sim.status !== 1) throw new Error(`Simulation failed: ${sim.error}`);

    const rawGas = BigInt(Math.ceil(sim.gas_used * 1.12));
    const gasLimit = rawGas > MAX_GAS_PER_EVM_CALL ? MAX_GAS_PER_EVM_CALL : rawGas;
    const coins = await spendable();
    const maxFee = maxGasFeeSats({ gasLimit, gasPrice: 1n });
    const extraTotal = extraOutputs.reduce((s, o) => s + o.amount, 0n);
    if (coins.total <= maxFee + extraTotal) {
      throw new Error(
        `Insufficient spendable VTXOs (${coins.total} sats <= ${maxFee + extraTotal} sats needed).`,
      );
    }

    const common = {
      inputs: coins.ids,
      outputs: [
        ...extraOutputs,
        { owner: ownerPub, amount: coins.total - maxFee - extraTotal },
      ],
      pubKey: ownerPub,
      nonce: await client.getEvmNonce(ownerPub),
      gasLimit,
    };

    const signed = await signEVMTx(
      "initCode" in txParams
        ? buildDeployTx({ ...common, initCode: txParams.initCode })
        : buildCallTx({ ...common, ...txParams }),
      signer,
    );
    const sent = (await client.sendEvmTx(signed)) as { result: { code: number; log: string } };
    if (sent.result.code !== 0) throw new Error(`Broadcast rejected: ${sent.result.log}`);

    const hash = await evmTxHash(signed);
    const receipt = await waitForReceipt(client, hash);
    if (receipt.status !== 1) throw new Error(`Reverted: ${receipt.error}`);
    return { hash, receipt };
  }

  const compiled = compileContracts();
  const poolArtifact = compiled.MockSignetYieldPool;
  const vaultArtifact = compiled.GuardedVault;

  const existingPool = process.env.POOL_ADDRESS?.trim();
  let poolAddress = existingPool ?? "";
  let poolTxHash = process.env.POOL_TX_HASH?.trim() ?? "";

  if (!poolAddress) {
    console.log("Deploying MockSignetYieldPool to Tachi Signet...");
    const poolInit = encodeDeployData({
      abi: poolArtifact.abi as Abi,
      bytecode: poolArtifact.bytecode,
      args: [650n, 4200n],
    });
    const poolDeploy = await sendEvm({ initCode: poolInit });
    poolAddress = poolDeploy.receipt.contract_address!;
    poolTxHash = poolDeploy.hash;
    console.log(`MockSignetYieldPool: ${poolAddress} (https://signet.tachibtcscan.com/tx/${poolTxHash})`);
  } else {
    console.log(`Reusing deployed MockSignetYieldPool: ${poolAddress}`);
  }

  console.log("Deploying GuardedVault to Tachi Signet...");
  const vaultInit = encodeDeployData({
    abi: vaultArtifact.abi as Abi,
    bytecode: vaultArtifact.bytecode,
    args: [agentEvm, 20_000n, 50_000n, 100_000n, 30n, 500_000n],
  });
  const vaultDeploy = await sendEvm({ initCode: vaultInit });
  const vaultAddress = vaultDeploy.receipt.contract_address!;
  console.log(`GuardedVault: ${vaultAddress} (https://signet.tachibtcscan.com/tx/${vaultDeploy.hash})`);

  console.log("Whitelisting MockSignetYieldPool inside GuardedVault...");
  const agentVtxos = await client.getAddressVtxos(agentPub);
  const agentSpendable = agentVtxos.vtxos
    .filter((v) => !v.spent && !v.locked)
    .reduce((s, v) => s + BigInt(v.amount), 0n);
  const ownerAfterDeploy = await spendable();
  const topUpAgent = agentSpendable < 5_000n && ownerAfterDeploy.total > 25_000n ? 15_000n : 0n;

  const wlData = encodeFunctionData({
    abi: vaultArtifact.abi as Abi,
    functionName: "setTargetWhitelist",
    args: [poolAddress, true],
  });
  const wlCall = await sendEvm(
    { to: vaultAddress, data: wlData },
    topUpAgent > 0n ? [{ owner: agentPub, amount: topUpAgent }] : [],
  );
  if (topUpAgent > 0n) {
    console.log(`Also funded AGENT with ${topUpAgent} test sats for autonomous/Red-Team gas.`);
  }
  console.log(`Whitelisted tx: https://signet.tachibtcscan.com/tx/${wlCall.hash}`);

  const deploymentsDir = path.join(rootDir, "deployments");
  fs.mkdirSync(deploymentsDir, { recursive: true });
  const out = {
    network: "tachi-signet-1",
    rpcUrl,
    ownerEvm,
    agentEvm,
    contracts: {
      MockSignetYieldPool: { address: poolAddress, txHash: poolTxHash },
      GuardedVault: { address: vaultAddress, txHash: vaultDeploy.hash },
    },
    whitelistTxHash: wlCall.hash,
    deployedAt: new Date().toISOString(),
  };
  fs.writeFileSync(path.join(deploymentsDir, "signet.json"), JSON.stringify(out, null, 2));
  console.log("Saved deployments/signet.json");
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
