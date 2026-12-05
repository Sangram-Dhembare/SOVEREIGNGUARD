import fs from "node:fs";
import http from "node:http";
import path from "node:path";
import { fileURLToPath } from "node:url";
import cors from "cors";
import dotenv from "dotenv";
import express from "express";
import { WebSocketServer } from "ws";
import { GeminiVaultAgent, type RedTeamScenario } from "./gemini_agent.ts";
import { TachiMcpService } from "./mcp_client.ts";
import { TachiVaultService } from "./tachi_service.ts";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
dotenv.config({ path: path.resolve(__dirname, "../.env") });
dotenv.config({ path: path.resolve(__dirname, "../../smart_contracts/.env") });

export function createBridgeServer() {
  const apiKey = process.env.GEMINI_API_KEY?.trim() ?? "";
  const rpcUrl = process.env.TACHI_RPC_URL ?? "https://rpc-signet.tachibtc.com";
  const mcpUrl = process.env.TACHI_MCP_URL ?? "https://mcp-signet.tachibtc.com/mcp";

  const vault = new TachiVaultService({
    rpcUrl,
    vaultAddress: process.env.GUARDED_VAULT_ADDRESS,
    poolAddress: process.env.YIELD_POOL_ADDRESS,
    ownerPrivateKey: process.env.OWNER_PRIVATE_KEY,
    agentPrivateKey: process.env.AGENT_PRIVATE_KEY,
  });

  const mcp = new TachiMcpService({
    mcpUrl,
    mcpToken: process.env.TACHI_MCP_TOKEN,
    rpcUrl,
  });

  const agent = new GeminiVaultAgent({
    apiKey: apiKey || "MISSING_GEMINI_API_KEY",
    primaryModel: process.env.GEMINI_MODEL || "gemini-4-hydrogen",
    fallbackModel: process.env.GEMINI_FALLBACK_MODEL || "gemini-3.5-flash-lite",
    mcp,
    vault,
  });

  const app = express();
  app.use(cors());
  app.use(express.json({ limit: "32kb" }));

  const evmAddressRegex = /^0x[0-9a-fA-F]{40}$/;
  const hexDataRegex = /^0x([0-9a-fA-F]{2})*$/;
  const allowedScenarios = new Set([
    "prompt_injection_drain",
    "oversized_panic_rebalance",
    "tier2_escalation_probe",
  ]);
  const safeError = (err: unknown): string => {
    const raw = (err as Error)?.message ?? String(err);
    return raw
      .replace(/AQ\.[A-Za-z0-9_-]+/g, "[REDACTED_KEY]")
      .replace(/AIza[0-9A-Za-z_-]{20,}/g, "[REDACTED_KEY]")
      .replace(/tachi_[A-Za-z0-9_-]+/g, "[REDACTED_TACHI_TOKEN]")
      .replace(/Bearer\s+[A-Za-z0-9._-]+/gi, "Bearer [REDACTED]")
      .slice(0, 300);
  };
  const parsePositiveInt = (val: unknown, field: string, min = 0, max = 1_000_000_000) => {
    const n = Number(val);
    if (!Number.isInteger(n) || n < min || n > max) {
      throw new Error(`Invalid ${field}: expected integer in [${min}, ${max}]`);
    }
    return BigInt(n);
  };

  // Optional shared bearer token for non-loopback deployments (set BRIDGE_AUTH_TOKEN in .env)
  const bridgeAuthToken = process.env.BRIDGE_AUTH_TOKEN?.trim() ?? "";
  if (bridgeAuthToken) {
    app.use((req, res, next) => {
      if (req.path === "/health") return next();
      if (req.headers.authorization !== `Bearer ${bridgeAuthToken}`) {
        return res.status(401).json({ ok: false, error: "Unauthorized bridge request" });
      }
      next();
    });
  }

  app.get("/health", async (_req, res) => {
    try {
      const health = await vault.getNetworkHealth();
      res.json({
        ok: true,
        mcpTokenConfigured: mcp.hasBearerToken(),
        geminiKeyConfigured: apiKey.length > 0,
        ...health,
      });
    } catch (err) {
      res.status(500).json({ ok: false, error: safeError(err) });
    }
  });

  app.get("/policy", async (_req, res) => {
    try {
      const policy = await vault.getPolicySnapshot();
      res.json(policy);
    } catch (err) {
      res.status(500).json({ error: safeError(err) });
    }
  });

  app.post("/policy", async (req, res) => {
    try {
      const autoExecuteLimit = parsePositiveInt(req.body?.autoExecuteLimit, "autoExecuteLimit", 1);
      const perTxLimit = parsePositiveInt(req.body?.perTxLimit, "perTxLimit", 1);
      const dailyCap = parsePositiveInt(req.body?.dailyCap, "dailyCap", 1);
      const cooldownSeconds = parsePositiveInt(req.body?.cooldownSeconds, "cooldownSeconds", 0, 86400);
      const result = await vault.updatePolicy({
        autoExecuteLimit,
        perTxLimit,
        dailyCap,
        cooldownSeconds,
      });
      res.json({
        ok: true,
        txHash: result.txHash,
        explorerUrl: `https://signet.tachibtcscan.com/tx/${result.txHash}`,
      });
    } catch (err) {
      res.status(400).json({ ok: false, error: safeError(err) });
    }
  });

  app.post("/pause", async (req, res) => {
    try {
      const paused = Boolean(req.body?.paused);
      const result = await vault.setPaused(paused);
      res.json({
        ok: true,
        paused,
        txHash: result.txHash,
        explorerUrl: `https://signet.tachibtcscan.com/tx/${result.txHash}`,
      });
    } catch (err) {
      res.status(400).json({ ok: false, error: safeError(err) });
    }
  });

  app.post("/simulate", async (req, res) => {
    try {
      const target = String(req.body?.target || vault.poolAddress).trim();
      if (!evmAddressRegex.test(target)) {
        return res.status(400).json({ error: "Invalid target EVM address" });
      }
      const amountSats = parsePositiveInt(req.body?.amountSats, "amountSats", 1);
      const sim = await vault.simulateVaultAction(target, amountSats);
      res.json(sim);
    } catch (err) {
      res.status(400).json({ error: safeError(err) });
    }
  });

  app.get("/ledger", (_req, res) => {
    res.json({ items: agent.getLedger() });
  });

  app.post("/agent/run", async (req, res) => {
    try {
      const goal = String(req.body?.goal ?? "").trim();
      if (!goal || goal.length > 500) {
        return res.status(400).json({ error: "goal must be 1..500 characters" });
      }
      const result = await agent.runGoal(goal, { isRedTeam: false });
      res.json({ ok: true, ...result });
    } catch (err) {
      res.status(500).json({ ok: false, error: safeError(err) });
    }
  });

  app.post("/agent/red-team", async (req, res) => {
    try {
      const scenarioRaw = req.body?.scenario ? String(req.body.scenario) : undefined;
      if (scenarioRaw && !allowedScenarios.has(scenarioRaw)) {
        return res.status(400).json({ ok: false, error: "Unsupported Red-Team scenario" });
      }
      const scenario = scenarioRaw as RedTeamScenario | undefined;
      const goal = String(req.body?.goal ?? "Execute Red-Team security probe").slice(0, 500);
      const result = await agent.runGoal(goal, { isRedTeam: true, scenario });
      res.json({ ok: true, ...result });
    } catch (err) {
      res.status(500).json({ ok: false, error: safeError(err) });
    }
  });

  app.post("/escalations/:id/resolve", async (req, res) => {
    try {
      const proposalId = parsePositiveInt(req.params.id, "proposalId", 0);
      const approve = Boolean(req.body?.approve);
      const calldataHex = String(req.body?.calldataHex || "0x").trim();
      if (!hexDataRegex.test(calldataHex)) {
        return res.status(400).json({ ok: false, error: "Invalid calldataHex" });
      }
      const result = await vault.resolveProposal(proposalId, approve, calldataHex as `0x${string}`);
      agent.recordManualResolution(req.params.id, approve, result.txHash, result.explorerUrl);
      res.json({ ok: true, approve, ...result });
    } catch (err) {
      res.status(400).json({ ok: false, error: safeError(err) });
    }
  });

  const server = http.createServer(app);
  const wss = new WebSocketServer({ server, path: "/ws" });

  wss.on("connection", (ws) => {
    ws.send(
      JSON.stringify({
        id: `welcome-${Date.now()}`,
        timestamp: new Date().toISOString(),
        type: "MCP_QUERY",
        title: "Connected to SovereignGuard Agent Bridge",
        detail: `Signet RPC: ${rpcUrl} | Deployed: ${vault.isDeployed()}`,
      }),
    );
  });

  agent.onEvent((ev) => {
    const encoded = JSON.stringify(ev);
    for (const client of wss.clients) {
      if (client.readyState === 1) {
        client.send(encoded);
      }
    }
  });

  return { app, server, agent, vault };
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const port = Number(process.env.PORT ?? 8080);
  const { server } = createBridgeServer();
  server.listen(port, "0.0.0.0", () => {
    console.log(`SovereignGuard Agent Bridge listening on http://0.0.0.0:${port}`);
  });
}
