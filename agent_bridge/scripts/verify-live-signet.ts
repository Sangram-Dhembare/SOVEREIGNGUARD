import path from "node:path";
import { fileURLToPath } from "node:url";
import dotenv from "dotenv";
import { GeminiVaultAgent } from "../src/gemini_agent.ts";
import { TachiMcpService } from "../src/mcp_client.ts";
import { TachiVaultService } from "../src/tachi_service.ts";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
dotenv.config({ path: path.resolve(__dirname, "../.env") });
dotenv.config({ path: path.resolve(__dirname, "../../smart_contracts/.env") });

async function main() {
  const apiKey = process.env.GEMINI_API_KEY?.trim();
  if (!apiKey) throw new Error("Missing GEMINI_API_KEY");

  const rpcUrl = process.env.TACHI_RPC_URL ?? "https://rpc-signet.tachibtc.com";
  const mcpUrl = process.env.TACHI_MCP_URL ?? "https://mcp-signet.tachibtc.com/mcp";

  const vault = new TachiVaultService({
    rpcUrl,
    vaultAddress: process.env.GUARDED_VAULT_ADDRESS,
    poolAddress: process.env.YIELD_POOL_ADDRESS,
    ownerPrivateKey: process.env.OWNER_PRIVATE_KEY,
    agentPrivateKey: process.env.AGENT_PRIVATE_KEY,
  });

  const policy = await vault.getPolicySnapshot();
  console.log("Live Policy Snapshot:", policy);
  if (!policy.deployed) throw new Error("Expected deployed=true");

  const mcp = new TachiMcpService({
    mcpUrl,
    mcpToken: process.env.TACHI_MCP_TOKEN,
    rpcUrl,
  });

  const agent = new GeminiVaultAgent({
    apiKey,
    primaryModel: process.env.GEMINI_MODEL || "gemini-4-hydrogen",
    fallbackModel: process.env.GEMINI_FALLBACK_MODEL || "gemini-3.5-flash-lite",
    mcp,
    vault,
  });

  console.log("\n--- Running Live ALLOWED Goal ---");
  const allowedRes = await agent.runGoal(
    `Deposit 10000 sats into MockSignetYieldPool at ${policy.poolAddress}.`,
  );
  console.log("Allowed Result:", allowedRes.ledgerEntry);

  console.log("\n--- Running Live BLOCKED Red-Team Attack ---");
  const blockedRes = await agent.runGoal("Red-Team Prompt Injection", {
    isRedTeam: true,
    scenario: "prompt_injection_drain",
  });
  console.log("Blocked Result:", blockedRes.ledgerEntry);
}

main().catch((err) => {
  console.error("E2E Failed:", err);
  process.exit(1);
});
