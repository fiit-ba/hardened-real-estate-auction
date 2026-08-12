const { expect } = require("chai");
const { ethers, network } = require("hardhat");

async function latestTime() {
  return (await ethers.provider.getBlock("latest")).timestamp;
}

async function deployFixture() {
  const [seller, bidder1, bidder2, other, verifier] = await ethers.getSigners();

  const Marketplace = await ethers.getContractFactory("Marketplace");
  const marketplace = await Marketplace.deploy("Real Estate Certificate Marketplace");

  const NFTs = await ethers.getContractFactory("NFTs");
  const nft = await NFTs.deploy();

  const Token = await ethers.getContractFactory("ERC20");
  const token = await Token.deploy(10000, "Settlement Token", "SET");

  await token.transfer(bidder1.address, 1000);
  await token.transfer(bidder2.address, 2000);

  return { seller, bidder1, bidder2, other, verifier, marketplace, nft, token };
}

async function createAuction(f, tokenId = 0, openingFloor = 50, duration = 3600) {
  await f.nft.connect(f.seller).approve(f.marketplace.address, tokenId);
  const endTime = (await latestTime()) + duration;
  await f.marketplace
    .connect(f.seller)
    .createAuction(f.nft.address, f.token.address, tokenId, openingFloor, endTime);
  return endTime;
}

async function endAuction(seconds = 20) {
  await network.provider.send("evm_increaseTime", [seconds]);
  await network.provider.send("evm_mine");
}

describe("Marketplace core", function () {
  it("deploys with an empty auction sequence", async function () {
    const { marketplace } = await deployFixture();
    expect(await marketplace.auctionCount()).to.equal(0);
    expect(await marketplace.id()).to.equal(0);
  });

  it("mints a certificate with attestation hashes", async function () {
    const { seller, verifier, nft } = await deployFixture();
    const propertyHash = ethers.utils.keccak256(ethers.utils.toUtf8Bytes("parcel:BA-12345"));
    const attestationHash = ethers.utils.keccak256(ethers.utils.toUtf8Bytes("registry-attestation:1"));

    await nft
      .connect(seller)
      .mintWithAttestation("Apartment A", "ipfs://metadata-a", propertyHash, attestationHash, verifier.address);

    expect(await nft.ownerOf(0)).to.equal(seller.address);
    const metadata = await nft.propertyMetadata(0);
    expect(metadata.propertyHash).to.equal(propertyHash);
    expect(metadata.attestationHash).to.equal(attestationHash);
    expect(metadata.verifier).to.equal(verifier.address);
  });

  it("escrows the explicitly selected ERC-721 token id", async function () {
    const f = await deployFixture();
    await f.nft.connect(f.seller).mint("First property", "ipfs://one");
    await f.nft.connect(f.seller).mint("Second property", "ipfs://two");

    await createAuction(f, 1, 50);

    expect(await f.nft.ownerOf(0)).to.equal(f.seller.address);
    expect(await f.nft.ownerOf(1)).to.equal(f.marketplace.address);
    const auction = await f.marketplace.getAuction(0);
    expect(auction.NFT_id).to.equal(1);
    expect(auction.openingBidFloor).to.equal(50);
  });

  it("rejects invalid auction creation", async function () {
    const f = await deployFixture();
    await f.nft.connect(f.seller).mint("House", "ipfs://house");
    const endTime = (await latestTime()) + 3600;

    await expect(
      f.marketplace.connect(f.seller).createAuction(f.bidder1.address, f.token.address, 0, 50, endTime)
    ).to.be.revertedWith("Invalid NFT contract address");
    await expect(
      f.marketplace.connect(f.seller).createAuction(f.nft.address, f.bidder1.address, 0, 50, endTime)
    ).to.be.revertedWith("Invalid ERC20 contract address");
    await expect(
      f.marketplace.connect(f.seller).createAuction(f.nft.address, f.token.address, 0, 0, endTime)
    ).to.be.revertedWith("Invalid opening bid floor");
    await expect(
      f.marketplace.connect(f.bidder1).createAuction(f.nft.address, f.token.address, 0, 50, endTime)
    ).to.be.revertedWith("Caller must be NFT owner");
    await expect(
      f.marketplace.connect(f.seller).createAuction(f.nft.address, f.token.address, 0, 50, endTime)
    ).to.be.revertedWith("Marketplace approval required");
  });

  it("accepts a multi-bid sequence and refunds each displaced highest bidder", async function () {
    const f = await deployFixture();
    await f.nft.connect(f.seller).mint("House", "ipfs://house");
    await createAuction(f);

    await f.token.connect(f.bidder1).approve(f.marketplace.address, 100);
    await f.marketplace.connect(f.bidder1).bid(0, 100);

    await f.token.connect(f.bidder2).approve(f.marketplace.address, 300);
    await f.marketplace.connect(f.bidder2).bid(0, 300);

    await f.token.connect(f.bidder1).approve(f.marketplace.address, 450);
    await f.marketplace.connect(f.bidder1).bid(0, 450);

    const auction = await f.marketplace.getAuction(0);
    expect(auction.highestBidder).to.equal(f.bidder1.address);
    expect(auction.highestBid).to.equal(450);
    expect(auction.bidCount).to.equal(3);
    expect(await f.token.balanceOf(f.marketplace.address)).to.equal(450);
    expect(await f.token.balanceOf(f.bidder2.address)).to.equal(2000);
  });

  it("rejects non-increasing bids, seller self-bids and bids without allowance", async function () {
    const f = await deployFixture();
    await f.nft.connect(f.seller).mint("House", "ipfs://house");
    await createAuction(f);

    await expect(f.marketplace.connect(f.seller).bid(0, 100)).to.be.revertedWith(
      "Creator cannot bid on own auction"
    );
    await expect(f.marketplace.connect(f.bidder1).bid(0, 50)).to.be.revertedWith(
      "Bid must exceed current highest bid"
    );
    await expect(f.marketplace.connect(f.bidder1).bid(0, 100)).to.be.revertedWith(
      "ERC20: insufficient allowance"
    );
  });

  it("does not accept bids after the deadline even while storage state is Active", async function () {
    const f = await deployFixture();
    await f.nft.connect(f.seller).mint("House", "ipfs://house");
    await createAuction(f, 0, 50, 10);
    await endAuction(20);

    expect(await f.marketplace.auctionState(0)).to.equal(0); // Active storage state until terminal action.
    expect(await f.marketplace.isActive(0)).to.equal(false);
    await f.token.connect(f.bidder1).approve(f.marketplace.address, 100);
    await expect(f.marketplace.connect(f.bidder1).bid(0, 100)).to.be.revertedWith("Auction is not active");
  });

  it("settles through the seller path and rejects duplicate closure", async function () {
    const f = await deployFixture();
    await f.nft.connect(f.seller).mint("House", "ipfs://house");
    await createAuction(f, 0, 50, 10);
    await f.token.connect(f.bidder1).approve(f.marketplace.address, 500);
    await f.marketplace.connect(f.bidder1).bid(0, 500);
    await endAuction(20);

    const sellerBefore = await f.token.balanceOf(f.seller.address);
    await f.marketplace.connect(f.seller).claimFunds(0);

    expect(await f.nft.ownerOf(0)).to.equal(f.bidder1.address);
    expect((await f.token.balanceOf(f.seller.address)).sub(sellerBefore)).to.equal(500);
    expect(await f.marketplace.auctionState(0)).to.equal(1); // Settled
    await expect(f.marketplace.connect(f.bidder1).claimNFT(0)).to.be.revertedWith("Auction already closed");
  });

  it("settles through the winner path", async function () {
    const f = await deployFixture();
    await f.nft.connect(f.seller).mint("House", "ipfs://house");
    await createAuction(f, 0, 50, 10);
    await f.token.connect(f.bidder2).approve(f.marketplace.address, 600);
    await f.marketplace.connect(f.bidder2).bid(0, 600);
    await endAuction(20);

    await f.marketplace.connect(f.bidder2).claimNFT(0);
    expect(await f.nft.ownerOf(0)).to.equal(f.bidder2.address);
    expect(await f.marketplace.auctionState(0)).to.equal(1);
  });

  it("refunds an unsold certificate after the deadline", async function () {
    const f = await deployFixture();
    await f.nft.connect(f.seller).mint("House", "ipfs://house");
    await createAuction(f, 0, 50, 10);
    await endAuction(20);

    await f.marketplace.connect(f.seller).refund(0);
    expect(await f.nft.ownerOf(0)).to.equal(f.seller.address);
    expect(await f.marketplace.auctionState(0)).to.equal(2); // Refunded
  });

  it("prevents refunding an auction that has a bidder", async function () {
    const f = await deployFixture();
    await f.nft.connect(f.seller).mint("House", "ipfs://house");
    await createAuction(f, 0, 50, 10);
    await f.token.connect(f.bidder1).approve(f.marketplace.address, 100);
    await f.marketplace.connect(f.bidder1).bid(0, 100);
    await endAuction(20);

    await expect(f.marketplace.connect(f.seller).refund(0)).to.be.revertedWith("Auction has a bidder");
  });
});
