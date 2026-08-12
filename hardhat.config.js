require("@nomiclabs/hardhat-waffle");
require("hardhat-gas-reporter");
require("solidity-coverage");

module.exports = {
  solidity: {
    version: "0.8.20",
    settings: {
      optimizer: { enabled: true, runs: 200 },
      evmVersion: "paris",
    },
  },
  gasReporter: {
    enabled: process.env.REPORT_GAS === "true",
    noColors: true,
    outputFile: process.env.GAS_REPORT_FILE || undefined,
  },
};
