// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import "../Marketplace.sol";

/// @title Governed deployment profile for the certificate auction
/// @notice Restricts NEW auctions to ERC-20 contracts admitted by a governance/admin address.
/// @dev Delisting does not invalidate already-created auctions, so existing escrow can still settle or refund.
contract GovernedMarketplace is Marketplace, Ownable {
    using SafeERC20 for IERC20;
    mapping(address => bool) public allowedSettlementToken;

    event SettlementTokenAdmissionChanged(address indexed token, bool allowed);

    constructor(string memory _name) Marketplace(_name) {}

    function setSettlementTokenAllowed(address token, bool allowed) external onlyOwner {
        require(token.code.length > 0, "Settlement token must be a contract");
        allowedSettlementToken[token] = allowed;
        emit SettlementTokenAdmissionChanged(token, allowed);
    }

    function createAuction(
        address _NFT_address,
        address _ERC20_address,
        uint256 _NFT_id,
        uint256 _openingBidFloor,
        uint256 _endTime
    ) public override returns (uint256 auctionID) {
        require(allowedSettlementToken[_ERC20_address], "Settlement token not admitted");
        return super.createAuction(_NFT_address, _ERC20_address, _NFT_id, _openingBidFloor, _endTime);
    }
    /// @dev Rejects fee-on-transfer and other inbound accounting mismatches even if a token was admitted by mistake.
    function _collectBidCurrency(IERC20 currency, address bidder, uint256 amount) internal override {
        uint256 beforeBalance = currency.balanceOf(address(this));
        currency.safeTransferFrom(bidder, address(this), amount);
        uint256 afterBalance = currency.balanceOf(address(this));
        require(afterBalance >= beforeBalance && afterBalance - beforeBalance == amount, "Unsupported token transfer semantics");
    }

    /// @dev Checks that the recipient receives exactly the recorded amount. Tokens with outbound fees/rebases are rejected.
    function _sendCurrency(IERC20 currency, address recipient, uint256 amount) internal override {
        uint256 beforeBalance = currency.balanceOf(recipient);
        currency.safeTransfer(recipient, amount);
        uint256 afterBalance = currency.balanceOf(recipient);
        require(afterBalance >= beforeBalance && afterBalance - beforeBalance == amount, "Unsupported token transfer semantics");
    }

}
