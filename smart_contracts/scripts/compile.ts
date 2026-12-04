import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import solc from "solc";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const rootDir = path.resolve(__dirname, "..");
const contractsDir = path.join(rootDir, "contracts");
const artifactsDir = path.join(rootDir, "artifacts");

export interface CompiledContract {
  name: string;
  abi: unknown[];
  bytecode: `0x${string}`;
}

export function compileContracts(): Record<string, CompiledContract> {
  const sources: Record<string, { content: string }> = {};
  for (const file of fs.readdirSync(contractsDir)) {
    if (file.endsWith(".sol")) {
      sources[file] = {
        content: fs.readFileSync(path.join(contractsDir, file), "utf8"),
      };
    }
  }

  const input = {
    language: "Solidity",
    sources,
    settings: {
      evmVersion: "cancun",
      viaIR: true,
      optimizer: { enabled: true, runs: 1 },
      outputSelection: {
        "*": {
          "*": ["abi", "evm.bytecode.object"],
        },
      },
    },
  };

  const output = JSON.parse(solc.compile(JSON.stringify(input)));

  if (output.errors) {
    const fatal = output.errors.filter((e: { severity: string }) => e.severity === "error");
    for (const err of output.errors) {
      console.log(`[solc ${err.severity}] ${err.formattedMessage}`);
    }
    if (fatal.length > 0) {
      throw new Error(`Solidity compilation failed with ${fatal.length} error(s).`);
    }
  }

  fs.mkdirSync(artifactsDir, { recursive: true });
  const compiled: Record<string, CompiledContract> = {};

  for (const [fileName, fileContracts] of Object.entries(output.contracts as Record<string, any>)) {
    for (const [contractName, artifact] of Object.entries(fileContracts as Record<string, any>)) {
      const bytecodeHex = `0x${artifact.evm.bytecode.object}` as `0x${string}`;
      const record: CompiledContract = {
        name: contractName,
        abi: artifact.abi,
        bytecode: bytecodeHex,
      };
      compiled[contractName] = record;
      fs.writeFileSync(
        path.join(artifactsDir, `${contractName}.json`),
        JSON.stringify({ contractName, source: fileName, ...record }, null, 2),
      );
      const byteSize = (bytecodeHex.length - 2) / 2;
      console.log(`Compiled ${contractName} (${byteSize} bytes) -> artifacts/${contractName}.json`);
    }
  }

  return compiled;
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  compileContracts();
}
