// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/IERC20.sol";

interface IAuctionMarketplace {
    function bid(uint256 auctionId, uint256 amount) external returns (bool);
    function claimNFT(uint256 auctionId) external;
}

/// @notice Adversarial winner that can bid but intentionally rejects ERC-721 safe transfers.
contract RejectingBidder {
    function approveAndBid(address token, address marketplace, uint256 auctionId, uint256 amount) external {
        IERC20(token).approve(marketplace, amount);
        IAuctionMarketplace(marketplace).bid(auctionId, amount);
    }

    function claim(address marketplace, uint256 auctionId) external {
        IAuctionMarketplace(marketplace).claimNFT(auctionId);
    }

    function onERC721Received(address, address, uint256, bytes calldata) external pure returns (bytes4) {
        revert("RejectingBidder: rejects NFT");
    }
}
