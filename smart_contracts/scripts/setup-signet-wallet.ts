import crypto from "node:crypto";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { schnorr, secp256k1 } from "@noble/curves/secp256k1.js";
import * as bitcoin from "bitcoinjs-lib";
import { TachiClient, evmAddressFromPubKey } from "@tachibtc/tachi-sdk-ts";
import "dotenv/config";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const rootDir = path.resolve(__dirname, "..");

function ensureKey(envVar: string): string {
  const existing = process.env[envVar]?.trim();
  if (existing && /^[0-9a-fA-F]{64}$/.test(existing.replace(/^0x/, ""))) {
    return existing.replace(/^0x/, "");
  }
  return crypto.randomBytes(32).toString("hex");
}

async function main() {
  const rpcUrl = process.env.TACHI_RPC_URL ?? "https://rpc-signet.tachibtc.com";
  const client = new TachiClient({ baseUrl: rpcUrl });

  const ownerPriv = ensureKey("OWNER_PRIVATE_KEY");
  const agentPriv = ensureKey("AGENT_PRIVATE_KEY");

  const ownerPub = Buffer.from(schnorr.getPublicKey(Buffer.from(ownerPriv, "hex"))).toString("hex");
  const agentPub = Buffer.from(schnorr.getPublicKey(Buffer.from(agentPriv, "hex"))).toString("hex");

  const ownerCompressed = Buffer.from(secp256k1.getPublicKey(Buffer.from(ownerPriv, "hex"), true));
  const agentCompressed = Buffer.from(secp256k1.getPublicKey(Buffer.from(agentPriv, "hex"), true));

  const ownerTb1p = bitcoin.address.toBech32(Buffer.from(ownerPub, "hex"), 1, "tb");
  const agentTb1p = bitcoin.address.toBech32(Buffer.from(agentPub, "hex"), 1, "tb");

  const ownerTb1q = bitcoin.payments.p2wpkh({
    pubkey: ownerCompressed,
    network: bitcoin.networks.testnet,
  }).address!;
  const agentTb1q = bitcoin.payments.p2wpkh({
    pubkey: agentCompressed,
    network: bitcoin.networks.testnet,
  }).address!;

  const ownerEvm = evmAddressFromPubKey(ownerPub);
  const agentEvm = evmAddressFromPubKey(agentPub);

  const envPath = path.join(rootDir, ".env");
  if (!fs.existsSync(envPath)) {
    fs.writeFileSync(
      envPath,
      `TACHI_RPC_URL=${rpcUrl}\nOWNER_PRIVATE_KEY=${ownerPriv}\nAGENT_PRIVATE_KEY=${agentPriv}\n`,
    );
    console.log(`Created ${envPath} with fresh Signet test keys (gitignored).`);
  }

  console.log("\n=== Tachi Signet Accounts ===");
  console.log("OWNER tb1p (Taproot/VTXO):", ownerTb1p);
  console.log("OWNER tb1q (SegWit L1)   :", ownerTb1q);
  console.log("OWNER x-only pubKey      :", ownerPub);
  console.log("OWNER EVM address        :", ownerEvm);
  console.log("");
  console.log("AGENT tb1p (Taproot/VTXO):", agentTb1p);
  console.log("AGENT tb1q (SegWit L1)   :", agentTb1q);
  console.log("AGENT x-only pubKey      :", agentPub);
  console.log("AGENT EVM address        :", agentEvm);

  for (const [label, pub] of [
    ["OWNER", ownerPub],
    ["AGENT", agentPub],
  ] as const) {
    try {
      const { vtxos } = await client.getAddressVtxos(pub);
      const spendable = vtxos.filter((v) => !v.spent && !v.locked);
      const total = spendable.reduce((s, v) => s + BigInt(v.amount), 0n);
      console.log(`${label} spendable VTXOs: ${spendable.length} (${total} sats)`);
    } catch (err) {
      console.log(`${label} VTXO query note: ${(err as Error).message}`);
    }
  }
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
