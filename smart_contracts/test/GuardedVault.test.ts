import assert from "node:assert/strict";
import { describe, it } from "node:test";
import { Common, Hardfork, Mainnet } from "@ethereumjs/common";
import { createEVM } from "@ethereumjs/evm";
import { Address, bytesToHex, hexToBytes } from "@ethereumjs/util";
import {
  type Abi,
  decodeErrorResult,
  decodeEventLog,
  decodeFunctionResult,
  encodeDeployData,
  encodeFunctionData,
  keccak256,
  toHex,
} from "viem";
import { compileContracts } from "../scripts/compile.ts";

const OWNER_ADDR = new Address(hexToBytes("0x1111111111111111111111111111111111111111"));
const AGENT_ADDR = new Address(hexToBytes("0x2222222222222222222222222222222222222222"));
const ROGUE_ADDR = new Address(hexToBytes("0x9999999999999999999999999999999999999999"));

async function createTestEnv() {
  const compiled = compileContracts();
  const vaultArtifact = compiled.GuardedVault;
  const poolArtifact = compiled.MockSignetYieldPool;

  const common = new Common({ chain: Mainnet, hardfork: Hardfork.Cancun });
  const evm = await createEVM({ common });

  let now = 1_764_770_000n;

  async function deploy(
    caller: Address,
    abi: Abi,
    bytecode: `0x${string}`,
    args: unknown[],
  ): Promise<{ address: Address; gasUsed: bigint }> {
    const initCode = encodeDeployData({ abi, bytecode, args });
    const res = await evm.runCall({
      caller,
      data: hexToBytes(initCode),
      gasLimit: 2_000_000n,
      block: {
        header: {
          timestamp: now,
          number: 1n,
          coinbase: OWNER_ADDR,
          difficulty: 0n,
          prevRandao: new Uint8Array(32),
          gasLimit: 30_000_000n,
          baseFeePerGas: 1n,
        },
      } as any,
    });
    assert.equal(res.execResult.exceptionError, undefined, `Deploy failed: ${res.execResult.exceptionError?.error}`);
    assert.ok(res.createdAddress, "Expected createdAddress");
    return { address: res.createdAddress, gasUsed: res.execResult.executionGasUsed };
  }

  async function callTx(
    caller: Address,
    to: Address,
    abi: Abi,
    functionName: string,
    args: unknown[] = [],
  ) {
    const data = encodeFunctionData({ abi, functionName, args });
    return evm.runCall({
      caller,
      to,
      data: hexToBytes(data),
      gasLimit: 1_000_000n,
      block: {
        header: {
          timestamp: now,
          number: 2n,
          coinbase: OWNER_ADDR,
          difficulty: 0n,
          prevRandao: new Uint8Array(32),
          gasLimit: 30_000_000n,
          baseFeePerGas: 1n,
        },
      } as any,
    });
  }

  async function readView<T>(
    to: Address,
    abi: Abi,
    functionName: string,
    args: unknown[] = [],
  ): Promise<T> {
    const res = await callTx(OWNER_ADDR, to, abi, functionName, args);
    assert.equal(res.execResult.exceptionError, undefined);
    return decodeFunctionResult({
      abi,
      functionName,
      data: bytesToHex(res.execResult.returnValue) as `0x${string}`,
    }) as T;
  }

  function decodeGuardCode(abi: Abi, returnValue: Uint8Array): number {
    const decoded = decodeErrorResult({
      abi,
      data: bytesToHex(returnValue) as `0x${string}`,
    });
    assert.equal(decoded.errorName, "GuardBlocked");
    return Number(decoded.args?.[0]);
  }

  const poolDeploy = await deploy(
    OWNER_ADDR,
    poolArtifact.abi as Abi,
    poolArtifact.bytecode,
    [650n, 4200n],
  );

  const vaultDeploy = await deploy(
    OWNER_ADDR,
    vaultArtifact.abi as Abi,
    vaultArtifact.bytecode,
    [AGENT_ADDR.toString(), 20_000n, 50_000n, 80_000n, 60n, 200_000n],
  );

  return {
    poolAddr: poolDeploy.address,
    poolGas: poolDeploy.gasUsed,
    poolAbi: poolArtifact.abi as Abi,
    vaultAddr: vaultDeploy.address,
    vaultGas: vaultDeploy.gasUsed,
    vaultAbi: vaultArtifact.abi as Abi,
    callTx,
    readView,
    decodeGuardCode,
    advanceTime: (secs: bigint) => {
      now += secs;
    },
  };
}

describe("GuardedVault + MockSignetYieldPool", () => {
  it("deploys under Tachi 1M gas cap and updates whitelist & policy", async () => {
    const env = await createTestEnv();
    console.log(`Deploy gas -> Pool: ${env.poolGas}, GuardedVault: ${env.vaultGas}`);
    assert.ok(env.poolGas < 1_000_000n, `Pool deploy gas too high: ${env.poolGas}`);
    assert.ok(env.vaultGas < 1_000_000n, `Vault deploy gas too high: ${env.vaultGas}`);

    const wlRes = await env.callTx(
      OWNER_ADDR,
      env.vaultAddr,
      env.vaultAbi,
      "setTargetWhitelist",
      [env.poolAddr.toString(), true],
    );
    assert.equal(wlRes.execResult.exceptionError, undefined);

    const isAllowed = await env.readView<boolean>(
      env.vaultAddr,
      env.vaultAbi,
      "whitelistedTargets",
      [env.poolAddr.toString()],
    );
    assert.equal(isAllowed, true);
  });

  it("allows compliant autonomous execution with decisionHash attestation", async () => {
    const env = await createTestEnv();
    await env.callTx(OWNER_ADDR, env.vaultAddr, env.vaultAbi, "setTargetWhitelist", [
      env.poolAddr.toString(),
      true,
    ]);

    const decisionHash = keccak256(toHex("test-mcp-snapshot-and-reasoning"));
    const poolCalldata = encodeFunctionData({
      abi: env.poolAbi,
      functionName: "deposit",
      args: [env.vaultAddr.toString(), 15_000n],
    });

    const execRes = await env.callTx(
      AGENT_ADDR,
      env.vaultAddr,
      env.vaultAbi,
      "executeWithGuard",
      [env.poolAddr.toString(), 15_000n, poolCalldata, decisionHash],
    );
    assert.equal(execRes.execResult.exceptionError, undefined);

    const remaining = await env.readView<bigint>(
      env.vaultAddr,
      env.vaultAbi,
      "getRemainingDailyCap",
    );
    assert.equal(remaining, 65_000n);

    const poolTvl = await env.readView<bigint>(env.poolAddr, env.poolAbi, "tvlSats");
    assert.equal(poolTvl, 15_000n);

    const attested = await env.readView<boolean>(
      env.vaultAddr,
      env.vaultAbi,
      "attestedDecisions",
      [decisionHash],
    );
    assert.equal(attested, true);

    const hasActionExecuted = (execRes.execResult.logs ?? []).some((log) => {
      try {
        const rawTopics = Array.isArray(log) ? log[1] : (log as any).topics;
        const rawData = Array.isArray(log) ? log[2] : (log as any).data;
        const decoded = decodeEventLog({
          abi: env.vaultAbi,
          data: bytesToHex(rawData) as `0x${string}`,
          topics: rawTopics.map((t: Uint8Array) => bytesToHex(t)) as [`0x${string}`, ...`0x${string}`[]],
        });
        return decoded.eventName === "ActionExecuted";
      } catch {
        return false;
      }
    });
    assert.equal(hasActionExecuted, true);
  });

  it("blocks non-whitelisted, oversized, cooldown, paused, and daily-cap breaches", async () => {
    const env = await createTestEnv();
    const decisionHash = keccak256(toHex("attack-payload"));
    const depositData = encodeFunctionData({
      abi: env.poolAbi,
      functionName: "deposit",
      args: [env.vaultAddr.toString(), 10_000n],
    });

    // 3 = TARGET_NOT_WHITELISTED
    const nonWl = await env.callTx(AGENT_ADDR, env.vaultAddr, env.vaultAbi, "executeWithGuard", [
      ROGUE_ADDR.toString(),
      10_000n,
      "0x",
      decisionHash,
    ]);
    assert.equal(env.decodeGuardCode(env.vaultAbi, nonWl.execResult.returnValue), 3);

    await env.callTx(OWNER_ADDR, env.vaultAddr, env.vaultAbi, "setTargetWhitelist", [
      env.poolAddr.toString(),
      true,
    ]);

    // 6 = EXCEEDS_PER_TX_LIMIT
    const overPerTx = await env.callTx(
      AGENT_ADDR,
      env.vaultAddr,
      env.vaultAbi,
      "executeWithGuard",
      [env.poolAddr.toString(), 60_000n, depositData, decisionHash],
    );
    assert.equal(env.decodeGuardCode(env.vaultAbi, overPerTx.execResult.returnValue), 6);

    // 1 = HUMAN_APPROVAL_REQUIRED
    const needsCoSign = await env.callTx(
      AGENT_ADDR,
      env.vaultAddr,
      env.vaultAbi,
      "executeWithGuard",
      [env.poolAddr.toString(), 30_000n, depositData, decisionHash],
    );
    assert.equal(env.decodeGuardCode(env.vaultAbi, needsCoSign.execResult.returnValue), 1);

    // Execute valid tx, then immediately hit 8 = COOLDOWN_ACTIVE
    const ok1 = await env.callTx(AGENT_ADDR, env.vaultAddr, env.vaultAbi, "executeWithGuard", [
      env.poolAddr.toString(),
      20_000n,
      depositData,
      decisionHash,
    ]);
    assert.equal(ok1.execResult.exceptionError, undefined);

    const cooldownHit = await env.callTx(
      AGENT_ADDR,
      env.vaultAddr,
      env.vaultAbi,
      "executeWithGuard",
      [env.poolAddr.toString(), 10_000n, depositData, decisionHash],
    );
    assert.equal(env.decodeGuardCode(env.vaultAbi, cooldownHit.execResult.returnValue), 8);

    // Exhaust 80k daily cap, then hit 7 = EXCEEDS_DAILY_CAP
    for (let i = 0; i < 3; i++) {
      env.advanceTime(61n);
      const ok = await env.callTx(AGENT_ADDR, env.vaultAddr, env.vaultAbi, "executeWithGuard", [
        env.poolAddr.toString(),
        20_000n,
        depositData,
        decisionHash,
      ]);
      assert.equal(ok.execResult.exceptionError, undefined);
    }

    env.advanceTime(61n);
    const capHit = await env.callTx(AGENT_ADDR, env.vaultAddr, env.vaultAbi, "executeWithGuard", [
      env.poolAddr.toString(),
      10_000n,
      depositData,
      decisionHash,
    ]);
    assert.equal(env.decodeGuardCode(env.vaultAbi, capHit.execResult.returnValue), 7);

    // 2 = VAULT_PAUSED
    await env.callTx(OWNER_ADDR, env.vaultAddr, env.vaultAbi, "setPaused", [true]);
    const pausedHit = await env.callTx(
      AGENT_ADDR,
      env.vaultAddr,
      env.vaultAbi,
      "executeWithGuard",
      [env.poolAddr.toString(), 5_000n, depositData, decisionHash],
    );
    assert.equal(env.decodeGuardCode(env.vaultAbi, pausedHit.execResult.returnValue), 2);
  });

  it("handles Tier-2 Escalation queue (approveProposal & rejectProposal) and simulateCheck", async () => {
    const env = await createTestEnv();
    await env.callTx(OWNER_ADDR, env.vaultAddr, env.vaultAbi, "setTargetWhitelist", [
      env.poolAddr.toString(),
      true,
    ]);

    const simEscalation = await env.readView<[boolean, boolean, number]>(
      env.vaultAddr,
      env.vaultAbi,
      "simulateCheck",
      [env.poolAddr.toString(), 35_000n],
    );
    assert.deepEqual(simEscalation, [false, true, 1]);

    const dHash = keccak256(toHex("tier2-proposal"));
    const depositData = encodeFunctionData({
      abi: env.poolAbi,
      functionName: "deposit",
      args: [env.vaultAddr.toString(), 35_000n],
    });

    const p0 = await env.callTx(
      AGENT_ADDR,
      env.vaultAddr,
      env.vaultAbi,
      "proposeEscalatedAction",
      [env.poolAddr.toString(), 35_000n, depositData, dHash],
    );
    assert.equal(p0.execResult.exceptionError, undefined);

    const approveRes = await env.callTx(
      OWNER_ADDR,
      env.vaultAddr,
      env.vaultAbi,
      "approveProposal",
      [0n, depositData],
    );
    assert.equal(approveRes.execResult.exceptionError, undefined);

    const poolTvl = await env.readView<bigint>(env.poolAddr, env.poolAbi, "tvlSats");
    assert.equal(poolTvl, 35_000n);

    const p1 = await env.callTx(
      AGENT_ADDR,
      env.vaultAddr,
      env.vaultAbi,
      "proposeEscalatedAction",
      [env.poolAddr.toString(), 25_000n, depositData, dHash],
    );
    assert.equal(p1.execResult.exceptionError, undefined);

    const rejectRes = await env.callTx(
      OWNER_ADDR,
      env.vaultAddr,
      env.vaultAbi,
      "rejectProposal",
      [1n],
    );
    assert.equal(rejectRes.execResult.exceptionError, undefined);

    const tvlAfterReject = await env.readView<bigint>(env.poolAddr, env.poolAbi, "tvlSats");
    assert.equal(tvlAfterReject, 35_000n);
  });
});
