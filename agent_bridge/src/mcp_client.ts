import { Client } from "@modelcontextprotocol/sdk/client/index.js";
import { StreamableHTTPClientTransport } from "@modelcontextprotocol/sdk/client/streamableHttp.js";
import { TachiClient } from "@tachibtc/tachi-sdk-ts";

export interface McpQueryResult {
  source: "tachi-mcp" | "tachi-daemon-rpc";
  tool: string;
  data: Record<string, unknown>;
}

export class TachiMcpService {
  private readonly mcpUrl: string;
  private readonly mcpToken: string;
  private readonly tachiClient: TachiClient;
  private client: Client | null = null;

  constructor(opts: { mcpUrl: string; mcpToken?: string; rpcUrl: string }) {
    this.mcpUrl = opts.mcpUrl;
    this.mcpToken = (opts.mcpToken ?? "").trim();
    this.tachiClient = new TachiClient({ baseUrl: opts.rpcUrl });
  }

  hasBearerToken(): boolean {
    return this.mcpToken.length > 0;
  }

  private async ensureConnected(): Promise<Client | null> {
    if (!this.hasBearerToken()) return null;
    if (this.client) return this.client;

    const client = new Client({ name: "sovereign-guard-bridge", version: "1.0.0" });
    const transport = new StreamableHTTPClientTransport(new URL(this.mcpUrl), {
      requestInit: {
        headers: {
          authorization: `Bearer ${this.mcpToken}`,
        },
      },
    });
    await client.connect(transport);
    this.client = client;
    return client;
  }

  async callTool(toolName: string, args: Record<string, unknown> = {}): Promise<McpQueryResult> {
    try {
      const mcp = await this.ensureConnected();
      if (mcp) {
        const res = await mcp.callTool({ name: toolName, arguments: args });
        if ((res as { isError?: boolean }).isError) {
          throw new Error(`MCP tool ${toolName} returned an error`);
        }
        const structured = (res as { structuredContent?: Record<string, unknown> }).structuredContent;
        return {
          source: "tachi-mcp",
          tool: toolName,
          data: structured ?? { content: res.content },
        };
      }
    } catch (err) {
      this.client = null;
      const msg = (err as Error)?.message ?? String(err);
      console.warn(`[TachiMcpService] MCP unavailable (${msg}), using daemon RPC fallback`);
    }

    // Fall back to Tachi Signet daemon RPC when MCP is unavailable
    if (toolName === "get_network_status") {
      const status = await this.tachiClient.getStatus();
      return {
        source: "tachi-daemon-rpc",
        tool: toolName,
        data: status as unknown as Record<string, unknown>,
      };
    }

    if (toolName === "get_balances" && typeof args.pubKey === "string") {
      const vtxos = await this.tachiClient.getAddressVtxos(args.pubKey);
      return {
        source: "tachi-daemon-rpc",
        tool: toolName,
        data: vtxos as unknown as Record<string, unknown>,
      };
    }

    const status = await this.tachiClient.getStatus();
    return {
      source: "tachi-daemon-rpc",
      tool: toolName,
      data: {
        note: "TACHI_MCP_TOKEN not set; returned live daemon status",
        status,
      },
    };
  }
}
