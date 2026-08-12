async function main() {
  const [deployer] = await ethers.getSigners();
  console.log("Deploying from:", deployer.address);

  const Marketplace = await ethers.getContractFactory("GovernedMarketplace");
  const marketplace = await Marketplace.deploy("Real Estate Certificate Marketplace");

  const NFT = await ethers.getContractFactory("VerifiedPropertyNFT");
  const nft = await NFT.deploy();

  const Token = await ethers.getContractFactory("ERC20");
  const token = await Token.deploy(1000000, "Settlement Token", "SET");

  await marketplace.setSettlementTokenAllowed(token.address, true);

  console.log("GovernedMarketplace:", marketplace.address);
  console.log("VerifiedPropertyNFT:", nft.address);
  console.log("SettlementToken:", token.address);
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
