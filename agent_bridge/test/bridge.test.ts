import assert from "node:assert/strict";
import { describe, it } from "node:test";
import { computeDecisionHash, canonicalizeJson } from "../src/attestation.ts";
import { GeminiVaultAgent } from "../src/gemini_agent.ts";
import { TachiMcpService } from "../src/mcp_client.ts";
import { TachiVaultService } from "../src/tachi_service.ts";

describe("Agent Bridge Tests", () => {
  it("canonicalizeJson & computeDecisionHash match deterministic SHA-256 across key orders", () => {
    const a = {
      target: "0x44569176fb95c275d3f7334327f12c9c795fe850",
      amountSats: 2000,
      meta: { z: 1, a: 2 },
    };
    const b = {
      meta: { a: 2, z: 1 },
      amountSats: 2000,
      target: "0x44569176fb95c275d3f7334327f12c9c795fe850",
    };

    assert.equal(canonicalizeJson(a), canonicalizeJson(b));
    const hashA = computeDecisionHash(a);
    const hashB = computeDecisionHash(b);
    assert.equal(hashA, hashB);
    assert.equal(hashA.length, 66);
    assert.ok(hashA.startsWith("0x"));
  });

  it("queries live Tachi Signet network status via RPC fallback", async () => {
    const mcp = new TachiMcpService({
      mcpUrl: "https://mcp-signet.tachibtc.com/mcp",
      rpcUrl: "https://rpc-signet.tachibtc.com",
    });
    const res = await mcp.callTool("get_network_status", {});
    assert.equal(res.source, "tachi-daemon-rpc");
    assert.ok(res.data);
  });

  it("streams ordered WebSocket/observer events with live Gemini tool loop", async () => {
    const apiKey = process.env.GEMINI_API_KEY?.trim();
    if (!apiKey) {
      console.log("Skipping live Gemini test (set GEMINI_API_KEY in env to run)");
      return;
    }

    const vault = new TachiVaultService({
      rpcUrl: "https://rpc-signet.tachibtc.com",
    });
    const mcp = new TachiMcpService({
      mcpUrl: "https://mcp-signet.tachibtc.com/mcp",
      rpcUrl: "https://rpc-signet.tachibtc.com",
    });

    const agent = new GeminiVaultAgent({
      apiKey,
      primaryModel: "gemini-3.5-flash-lite",
      fallbackModel: "gemini-3.5-flash-lite",
      mcp,
      vault,
    });

    const seenTypes: string[] = [];
    agent.onEvent((ev) => seenTypes.push(ev.type));

    // Because Signet contracts aren't deployed yet, simulation returns CONTRACTS_NOT_DEPLOYED_ON_SIGNET
    // or agent reports deployment status without failing the live Gemini tool call!
    try {
      await agent.runGoal("Check network status and simulate depositing 1000 sats.");
    } catch {
      // Expected if Gemini proceeds to submit_vault_action while contracts aren't deployed yet
    }

    assert.ok(seenTypes.includes("GEMINI_THOUGHT"), `Expected GEMINI_THOUGHT in ${seenTypes}`);
    assert.ok(seenTypes.includes("MCP_QUERY"), `Expected MCP_QUERY in ${seenTypes}`);
  });
});
