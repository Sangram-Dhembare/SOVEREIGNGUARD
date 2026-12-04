import { schnorr, secp256k1 } from "@noble/curves/secp256k1.js";
import { TachiClient } from "@tachibtc/tachi-sdk-ts";
import {
  type TaprootSigner,
  broadcastTachiTx,
  buildTachiTxDeposit,
  signTachiTx,
  vtxoIdFromDeposit,
  waitForVtxoCommit,
} from "@tachibtc/taurus-vault-core";
import "dotenv/config";

async function main() {
  const rpcUrl = process.env.TACHI_RPC_URL ?? "https://rpc-signet.tachibtc.com";
  const ownerPrivHex = process.env.OWNER_PRIVATE_KEY?.replace(/^0x/, "").trim();
  if (!ownerPrivHex || ownerPrivHex.length !== 64) {
    throw new Error("Missing OWNER_PRIVATE_KEY in .env");
  }

  const privBytes = Buffer.from(ownerPrivHex, "hex");
  const xOnlyPub = Buffer.from(schnorr.getPublicKey(privBytes));
  const compressedPub = Buffer.from(secp256k1.getPublicKey(privBytes, true));

  const client = new TachiClient({ baseUrl: rpcUrl });
  const { vtxos } = await client.getAddressVtxos(xOnlyPub.toString("hex"));
  const unspent = vtxos.filter((v) => !v.spent && !v.locked);
  if (unspent.length > 0) {
    const sum = unspent.reduce((s, v) => s + BigInt(v.amount), 0n);
    console.log(`OWNER already has ${unspent.length} spendable VTXO(s) totaling ${sum} sats.`);
    return;
  }

  const addrInfo = await client.getAddress(xOnlyPub.toString("hex"));
  const nonce = BigInt(addrInfo.nonce ?? 0);

  const userSigner: TaprootSigner = {
    publicKey: compressedPub,
    sign: (h) => Buffer.from(secp256k1.sign(h, privBytes)),
    signSchnorr: (h) => Buffer.from(schnorr.sign(h, privBytes)),
  };

  console.log(`Building DEPOSIT TachiTx for xOnly=${xOnlyPub.toString("hex")} nonce=${nonce}...`);
  const draft = buildTachiTxDeposit({
    userXOnly: xOnlyPub,
    amountSats: 50_000n,
    nonce,
    feeSats: 2n,
  });
  const signed = await signTachiTx(draft, userSigner);
  const broadcastRes = await broadcastTachiTx(signed, {
    url: `${rpcUrl}/tachi_txBroadcastSync`,
  });
  console.log("Broadcast accepted:", broadcastRes);

  const vtxoId = vtxoIdFromDeposit(signed, 0);
  console.log("Waiting for VTXO commit:", vtxoId.toString("hex"));
  await waitForVtxoCommit(vtxoId, {
    baseUrl: rpcUrl,
    overallTimeoutMs: 60_000,
    pollIntervalMs: 1_500,
  });

  const updated = await client.getAddressVtxos(xOnlyPub.toString("hex"));
  const total = updated.vtxos
    .filter((v) => !v.spent && !v.locked)
    .reduce((s, v) => s + BigInt(v.amount), 0n);
  console.log(`SUCCESS! OWNER spendable VTXOs: ${updated.vtxos.length} (${total} sats)`);
}

main().catch((err) => {
  console.error("Deposit error:", err);
  process.exit(1);
});
