// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import "@openzeppelin/contracts/token/ERC721/IERC721.sol";
import "@openzeppelin/contracts/token/ERC721/IERC721Receiver.sol";

/// @title Tokenized real-estate certificate auction core
/// @notice Escrows an ERC-721 certificate and settles bids in a same-chain ERC-20.
/// @dev Legal title transfer, identity checks, token admission and proof-of-existence
///      validation are external to this minimal core. For a governed deployment use
///      production/GovernedMarketplace.sol.
contract Marketplace is IERC721Receiver, ReentrancyGuard {
    using SafeERC20 for IERC20;

    string public name;
    uint256 public id;

    enum AuctionState {
        Active,
        Settled,
        Refunded
    }

    struct Auction {
        uint256 index;
        address NFT_address;
        address ERC20_address;
        uint256 NFT_id;
        address creator;
        address highestBidder;
        uint256 highestBid;
        uint256 openingBidFloor;
        uint256 endTime;
        uint256 bidCount;
        AuctionState state;
    }

    Auction[] private allAuctions;

    event NewAuction(
        uint256 indexed auctionID,
        address indexed NFT_address,
        address indexed ERC20_address,
        uint256 NFT_id,
        address owner,
        uint256 openingBidFloor,
        uint256 endTime
    );

    event NewBid(uint256 indexed auctionID, address indexed bidder, uint256 bid);

    event AuctionSettled(
        uint256 indexed auctionID,
        uint256 indexed NFT_id,
        address indexed winner,
        address seller,
        address settlementToken,
        uint256 settlementAmount
    );

    event Refund(uint256 indexed auctionID, uint256 indexed NFT_id, address indexed seller);

    constructor(string memory _name) {
        name = _name;
    }

    function _isContract(address account) internal view returns (bool) {
        return account.code.length > 0;
    }

    /// @notice Creates an auction and transfers the selected certificate to escrow.
    /// @param _openingBidFloor Public strict opening floor. The first accepted bid must be greater than this value.
    function createAuction(
        address _NFT_address,
        address _ERC20_address,
        uint256 _NFT_id,
        uint256 _openingBidFloor,
        uint256 _endTime
    ) public virtual nonReentrant returns (uint256 auctionID) {
        require(_isContract(_NFT_address), "Invalid NFT contract address");
        require(_isContract(_ERC20_address), "Invalid ERC20 contract address");
        require(_endTime > block.timestamp, "Invalid end time for auction");
        require(_openingBidFloor > 0, "Invalid opening bid floor");

        IERC721 nft = IERC721(_NFT_address);
        require(nft.ownerOf(_NFT_id) == msg.sender, "Caller must be NFT owner");
        require(
            nft.getApproved(_NFT_id) == address(this) || nft.isApprovedForAll(msg.sender, address(this)),
            "Marketplace approval required"
        );

        auctionID = id;
        id += 1;

        allAuctions.push(
            Auction({
                index: auctionID,
                NFT_address: _NFT_address,
                ERC20_address: _ERC20_address,
                NFT_id: _NFT_id,
                creator: msg.sender,
                highestBidder: address(0),
                highestBid: _openingBidFloor,
                openingBidFloor: _openingBidFloor,
                endTime: _endTime,
                bidCount: 0,
                state: AuctionState.Active
            })
        );

        nft.safeTransferFrom(msg.sender, address(this), _NFT_id);

        emit NewAuction(
            auctionID,
            _NFT_address,
            _ERC20_address,
            _NFT_id,
            msg.sender,
            _openingBidFloor,
            _endTime
        );
    }

    function auctionCount() external view returns (uint256) {
        return allAuctions.length;
    }

    function getAuction(uint256 _auctionID) external view returns (Auction memory) {
        require(_auctionID < allAuctions.length, "Invalid auction id");
        return allAuctions[_auctionID];
    }

    function auctionState(uint256 _auctionID) external view returns (AuctionState) {
        require(_auctionID < allAuctions.length, "Invalid auction id");
        return allAuctions[_auctionID].state;
    }

    /// @notice True only while bidding is permitted. Storage state may remain Active after the deadline until terminal closure.
    function isActive(uint256 _auctionID) public view returns (bool) {
        require(_auctionID < allAuctions.length, "Invalid auction id");
        Auction storage auction = allAuctions[_auctionID];
        return auction.state == AuctionState.Active && block.timestamp < auction.endTime;
    }

    function getHighestBidder(uint256 _auctionID) external view returns (address) {
        require(_auctionID < allAuctions.length, "Invalid auction id");
        return allAuctions[_auctionID].highestBidder;
    }

    function getHighestBid(uint256 _auctionID) external view returns (uint256) {
        require(_auctionID < allAuctions.length, "Invalid auction id");
        return allAuctions[_auctionID].highestBid;
    }

    /// @notice Places a strictly increasing bid and refunds the displaced bidder in the same transaction.
    /// @dev The minimal core assumes an admitted value-preserving ERC-20. The governed release profile
    ///      enforces admission for new auctions. Same-address seller self-bids are rejected, but Sybil/shill
    ///      bidding from related addresses is outside the contract threat model.
    function bid(uint256 _auctionID, uint256 _bid) external nonReentrant returns (bool) {
        require(_auctionID < allAuctions.length, "Invalid auction id");
        require(isActive(_auctionID), "Auction is not active");

        Auction storage auction = allAuctions[_auctionID];
        require(_bid > auction.highestBid, "Bid must exceed current highest bid");
        require(msg.sender != auction.creator, "Creator cannot bid on own auction");

        IERC20 currency = IERC20(auction.ERC20_address);
        address previousBidder = auction.highestBidder;
        uint256 previousBid = auction.highestBid;

        _collectBidCurrency(currency, msg.sender, _bid);

        auction.highestBidder = msg.sender;
        auction.highestBid = _bid;
        auction.bidCount += 1;

        if (previousBidder != address(0)) {
            _sendCurrency(currency, previousBidder, previousBid);
        }

        emit NewBid(_auctionID, msg.sender, _bid);
        return true;
    }

    /// @notice Winner-triggered terminal settlement. Transfers certificate and payment atomically.
    function claimNFT(uint256 _auctionID) external nonReentrant {
        require(_auctionID < allAuctions.length, "Invalid auction id");
        Auction storage auction = allAuctions[_auctionID];
        require(auction.highestBidder == msg.sender, "Only auction winner can settle");
        _settle(_auctionID);
    }

    /// @notice Seller-triggered terminal settlement. Transfers certificate and payment atomically.
    function claimFunds(uint256 _auctionID) external nonReentrant {
        require(_auctionID < allAuctions.length, "Invalid auction id");
        Auction storage auction = allAuctions[_auctionID];
        require(auction.creator == msg.sender, "Only auction creator can settle");
        _settle(_auctionID);
    }

    function _settle(uint256 _auctionID) internal {
        Auction storage auction = allAuctions[_auctionID];
        require(auction.state == AuctionState.Active, "Auction already closed");
        require(block.timestamp >= auction.endTime, "Auction is still active");
        require(auction.highestBidder != address(0), "Auction has no bids");

        // Effects before interactions. Any failed external transfer reverts the entire transaction,
        // including this state transition.
        auction.state = AuctionState.Settled;

        IERC721(auction.NFT_address).safeTransferFrom(address(this), auction.highestBidder, auction.NFT_id);
        _sendCurrency(IERC20(auction.ERC20_address), auction.creator, auction.highestBid);

        emit AuctionSettled(
            _auctionID,
            auction.NFT_id,
            auction.highestBidder,
            auction.creator,
            auction.ERC20_address,
            auction.highestBid
        );
    }

    /// @dev Transfer hooks are virtual so governed deployment profiles can enforce stricter token semantics.
    function _collectBidCurrency(IERC20 currency, address bidder, uint256 amount) internal virtual {
        currency.safeTransferFrom(bidder, address(this), amount);
    }

    function _sendCurrency(IERC20 currency, address recipient, uint256 amount) internal virtual {
        currency.safeTransfer(recipient, amount);
    }

    function refund(uint256 _auctionID) external nonReentrant {
        require(_auctionID < allAuctions.length, "Invalid auction id");
        Auction storage auction = allAuctions[_auctionID];
        require(auction.creator == msg.sender, "Only auction creator can refund");
        require(auction.state == AuctionState.Active, "Auction already closed");
        require(block.timestamp >= auction.endTime, "Auction is still active");
        require(auction.highestBidder == address(0), "Auction has a bidder");

        auction.state = AuctionState.Refunded;
        IERC721(auction.NFT_address).safeTransferFrom(address(this), auction.creator, auction.NFT_id);

        emit Refund(_auctionID, auction.NFT_id, msg.sender);
    }

    function onERC721Received(address, address, uint256, bytes memory) public pure override returns (bytes4) {
        return IERC721Receiver.onERC721Received.selector;
    }
}
