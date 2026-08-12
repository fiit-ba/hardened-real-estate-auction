// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {ERC20 as OpenZeppelinERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";

/// @title Reproducible test settlement token
/// @notice Used only in tests and local benchmarks. Production deployments should admit independently reviewed tokens.
contract ERC20 is OpenZeppelinERC20 {
    constructor(uint256 initialSupply, string memory tokenName, string memory tokenSymbol)
        OpenZeppelinERC20(tokenName, tokenSymbol)
    {
        _mint(msg.sender, initialSupply * 10 ** decimals());
    }
}
