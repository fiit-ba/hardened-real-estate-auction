// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";

/// @notice Adversarial ERC-20 mock that returns false from transfer/transferFrom.
contract FalseReturnToken is ERC20 {
    constructor(uint256 initialSupply) ERC20("False Return Token", "FALSE") {
        _mint(msg.sender, initialSupply * 10 ** decimals());
    }

    function transfer(address, uint256) public pure override returns (bool) {
        return false;
    }

    function transferFrom(address, address, uint256) public pure override returns (bool) {
        return false;
    }
}
