const fs = require("fs");
const path = require("path");
const solc = require("solc");

const root = process.cwd();
const contractsRoot = path.join(root, "contracts");
const sources = {};

function collectSolidityFiles(dir) {
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) {
      collectSolidityFiles(full);
    } else if (entry.isFile() && entry.name.endsWith(".sol")) {
      const sourceName = path.relative(root, full).split(path.sep).join("/");
      sources[sourceName] = { content: fs.readFileSync(full, "utf8") };
    }
  }
}

collectSolidityFiles(contractsRoot);

function findImports(importPath) {
  const normalized = importPath.split("/").join(path.sep);
  const candidates = [
    path.join(root, normalized),
    path.join(root, "node_modules", normalized),
  ];
  for (const candidate of candidates) {
    if (fs.existsSync(candidate) && fs.statSync(candidate).isFile()) {
      return { contents: fs.readFileSync(candidate, "utf8") };
    }
  }
  return { error: `File not found: ${importPath}` };
}

const input = {
  language: "Solidity",
  sources,
  settings: {
    optimizer: { enabled: true, runs: 200 },
    evmVersion: "paris",
    outputSelection: {
      "*": {
        "*": ["abi", "evm.bytecode", "evm.deployedBytecode", "evm.methodIdentifiers"],
      },
    },
  },
};

const output = JSON.parse(solc.compile(JSON.stringify(input), { import: findImports }));
if (output.errors) {
  for (const error of output.errors) {
    console.log(`${error.severity}: ${error.formattedMessage}`);
  }
  if (output.errors.some((error) => error.severity === "error")) {
    process.exit(1);
  }
}

for (const [sourceName, contracts] of Object.entries(output.contracts || {})) {
  if (!sourceName.startsWith("contracts/")) continue;
  for (const [contractName, contract] of Object.entries(contracts)) {
    const outDir = path.join(root, "artifacts", sourceName);
    fs.mkdirSync(outDir, { recursive: true });
    const artifact = {
      _format: "hh-sol-artifact-1",
      contractName,
      sourceName,
      abi: contract.abi,
      bytecode: `0x${contract.evm.bytecode.object}`,
      deployedBytecode: `0x${contract.evm.deployedBytecode.object}`,
      linkReferences: contract.evm.bytecode.linkReferences || {},
      deployedLinkReferences: contract.evm.deployedBytecode.linkReferences || {},
    };
    fs.writeFileSync(path.join(outDir, `${contractName}.json`), JSON.stringify(artifact, null, 2));
  }
}

console.log(`Compiled ${Object.keys(sources).length} source files with solc ${solc.version()}`);
