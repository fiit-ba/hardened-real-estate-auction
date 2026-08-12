// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";

/// @notice Adversarial test token that burns a 1% fee on every transfer.
/// @dev It is intentionally incompatible with the auction accounting assumption and must not be admitted.
contract FeeOnTransferToken is ERC20 {
    constructor(uint256 initialSupply) ERC20("Fee Token", "FEE") {
        _mint(msg.sender, initialSupply * 10 ** decimals());
    }

    function _transfer(address from, address to, uint256 amount) internal override {
        uint256 fee = amount / 100;
        if (fee > 0) {
            super._transfer(from, address(0x000000000000000000000000000000000000dEaD), fee);
        }
        super._transfer(from, to, amount - fee);
    }
}
