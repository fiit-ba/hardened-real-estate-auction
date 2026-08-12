const { expect } = require("chai");
const { ethers, network } = require("hardhat");

async function now() {
  return (await ethers.provider.getBlock("latest")).timestamp;
}

async function fixture() {
  const [admin, seller, bidder, outsider] = await ethers.getSigners();

  const Marketplace = await ethers.getContractFactory("GovernedMarketplace");
  const market = await Marketplace.connect(admin).deploy("Governed Real Estate Certificate Marketplace");

  const NFT = await ethers.getContractFactory("VerifiedPropertyNFT");
  const nft = await NFT.connect(admin).deploy();

  const Token = await ethers.getContractFactory("ERC20");
  const token = await Token.connect(admin).deploy(10000, "Settlement Token", "SET");
  await token.connect(admin).transfer(bidder.address, 2000);

  return { admin, seller, bidder, outsider, market, nft, token };
}

async function mintVerified(f) {
  const propertyHash = ethers.utils.keccak256(ethers.utils.toUtf8Bytes("parcel:811-42"));
  const attestationHash = ethers.utils.keccak256(ethers.utils.toUtf8Bytes("attestation:v1"));
  await f.nft
    .connect(f.admin)
    .mintWithAttestation(f.seller.address, "ipfs://verified-property", propertyHash, attestationHash);
}

async function create(f, tokenAddress) {
  await f.nft.connect(f.seller).approve(f.market.address, 0);
  await f.market
    .connect(f.seller)
    .createAuction(f.nft.address, tokenAddress, 0, 50, (await now()) + 3600);
}

describe("Governed production profile", function () {
  it("restricts certificate minting to an authorized issuer", async function () {
    const f = await fixture();
    const propertyHash = ethers.utils.keccak256(ethers.utils.toUtf8Bytes("parcel:1"));
    const attestationHash = ethers.utils.keccak256(ethers.utils.toUtf8Bytes("attestation:1"));

    await expect(
      f.nft.connect(f.outsider).mintWithAttestation(f.outsider.address, "ipfs://x", propertyHash, attestationHash)
    ).to.be.reverted;

    await f.nft
      .connect(f.admin)
      .mintWithAttestation(f.seller.address, "ipfs://x", propertyHash, attestationHash);
    expect(await f.nft.ownerOf(0)).to.equal(f.seller.address);
    expect((await f.nft.propertyMetadata(0)).issuer).to.equal(f.admin.address);
  });

  it("allows only the marketplace owner to change settlement-token admission", async function () {
    const f = await fixture();
    await expect(f.market.connect(f.outsider).setSettlementTokenAllowed(f.token.address, true)).to.be.reverted;
    await f.market.connect(f.admin).setSettlementTokenAllowed(f.token.address, true);
    expect(await f.market.allowedSettlementToken(f.token.address)).to.equal(true);
  });

  it("rejects new auctions for non-admitted settlement tokens", async function () {
    const f = await fixture();
    await mintVerified(f);
    await f.nft.connect(f.seller).approve(f.market.address, 0);
    await expect(
      f.market.connect(f.seller).createAuction(f.nft.address, f.token.address, 0, 50, (await now()) + 3600)
    ).to.be.revertedWith("Settlement token not admitted");
  });

  it("accepts an admitted standard ERC-20", async function () {
    const f = await fixture();
    await mintVerified(f);
    await f.market.connect(f.admin).setSettlementTokenAllowed(f.token.address, true);
    await create(f, f.token.address);
    expect(await f.nft.ownerOf(0)).to.equal(f.market.address);
  });

  it("rejects fee-on-transfer behavior even if the token is accidentally admitted", async function () {
    const f = await fixture();
    await mintVerified(f);

    const FeeToken = await ethers.getContractFactory("FeeOnTransferToken");
    const feeToken = await FeeToken.connect(f.admin).deploy(10000);
    await feeToken.connect(f.admin).transfer(f.bidder.address, 1000);

    await f.market.connect(f.admin).setSettlementTokenAllowed(feeToken.address, true);
    await create(f, feeToken.address);

    await feeToken.connect(f.bidder).approve(f.market.address, 100);
    await expect(f.market.connect(f.bidder).bid(0, 100)).to.be.revertedWith(
      "Unsupported token transfer semantics"
    );
    expect(await feeToken.balanceOf(f.market.address)).to.equal(0);
  });

  it("SafeERC20 rejects a token that returns false from transferFrom", async function () {
    const f = await fixture();
    await mintVerified(f);

    const FalseToken = await ethers.getContractFactory("FalseReturnToken");
    const falseToken = await FalseToken.connect(f.admin).deploy(10000);
    // The mock deliberately does not transfer through transfer(); use its deployer as the bidder for this test.
    await f.market.connect(f.admin).setSettlementTokenAllowed(falseToken.address, true);
    await f.nft.connect(f.seller).approve(f.market.address, 0);
    await f.market
      .connect(f.seller)
      .createAuction(f.nft.address, falseToken.address, 0, 50, (await now()) + 3600);

    await falseToken.connect(f.admin).approve(f.market.address, 100);
    await expect(f.market.connect(f.admin).bid(0, 100)).to.be.revertedWith(
      "SafeERC20: ERC20 operation did not succeed"
    );
  });

  it("preserves terminal state atomically when a contract winner rejects the NFT", async function () {
    const f = await fixture();
    await mintVerified(f);
    await f.market.connect(f.admin).setSettlementTokenAllowed(f.token.address, true);
    await create(f, f.token.address);

    const RejectingBidder = await ethers.getContractFactory("RejectingBidder");
    const rejecting = await RejectingBidder.connect(f.admin).deploy();
    await f.token.connect(f.admin).transfer(rejecting.address, 500);

    // Ask the bidder contract to approve and bid.
    await rejecting.connect(f.admin).approveAndBid(f.token.address, f.market.address, 0, 300);

    await network.provider.send("evm_increaseTime", [4000]);
    await network.provider.send("evm_mine");

    await expect(rejecting.connect(f.admin).claim(f.market.address, 0)).to.be.revertedWith(
      "RejectingBidder: rejects NFT"
    );
    expect(await f.market.auctionState(0)).to.equal(0); // Entire settlement rolled back.
    expect(await f.nft.ownerOf(0)).to.equal(f.market.address);
    expect(await f.token.balanceOf(f.market.address)).to.equal(300);
  });
});
