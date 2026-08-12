# Hardened Real-Estate Certificate Auction

Research artifact for **A Hardened ERC-721/ERC-20 Auction Protocol for Tokenized Real-Estate Certificates**.

## Scope

The contracts implement an Ethereum auction and settlement layer for an ERC-721 **property certificate handle**. They do **not** make an NFT equivalent to legal title and do not replace a land registry, notary, identity provider, KYC/AML process, tax authority, or court.

The repository deliberately separates two profiles:

- **Measured research core** - `Marketplace.sol`, `NFTs.sol`, `ERC20.sol`. This keeps the compact protocol used for the paper's reproducible lifecycle/gas discussion.
- **Recommended governed profile** - `production/GovernedMarketplace.sol` and `production/VerifiedPropertyNFT.sol`. This adds settlement-token admission, exact-transfer accounting checks, and issuer-controlled certificate minting.

For any public demonstration, prefer the governed profile.

## Security-relevant improvements

The released source addresses the main engineering concerns raised during peer review:

- ERC-721 escrow uses the explicitly stored token ID; no hard-coded token identifier.
- ERC-20 operations use OpenZeppelin `SafeERC20`.
- `ReentrancyGuard` protects bid, settlement, and refund transitions.
- Explicit terminal states prevent duplicate settlement/refund.
- The public opening threshold is named `openingBidFloor` to avoid implying a hidden reserve.
- `GovernedMarketplace` allows only administrator-admitted settlement tokens for new auctions.
- The governed profile checks exact token balance deltas on inbound and outbound settlement transfers, rejecting fee-on-transfer/accounting-incompatible behaviour.
- `VerifiedPropertyNFT` uses an issuer role, so arbitrary users cannot create certificates in the governed profile.
- Adversarial mocks cover false-return ERC-20 behaviour, fee-on-transfer behaviour, and an ERC-721 receiver that rejects settlement.
- Tests cover both seller-triggered (`claimFunds`) and winner-triggered (`claimNFT`) settlement, multiple bids/refunds, deadline semantics, duplicate closure, and unsold refund.

These controls still do **not** solve rebasing-token governance risk, pausing/blacklisting by a token issuer, malicious upgrades of a settlement token, Sybil/shill bidding, forged off-chain evidence, or legal-title disputes. See [`docs/SECURITY_MODEL.md`](docs/SECURITY_MODEL.md).

## Repository layout

```text
contracts/
  ERC20.sol                         # reproducible standard settlement token
  NFTs.sol                          # reproducible certificate NFT baseline
  Marketplace.sol                   # minimal auction/escrow core
  production/
    GovernedMarketplace.sol         # ERC-20 admission + exact transfer checks
    VerifiedPropertyNFT.sol         # issuer-controlled certificate minting
  mocks/
    FeeOnTransferToken.sol          # adversarial ERC-20 mock
    FalseReturnToken.sol            # non-standard false-return mock
    RejectingBidder.sol             # settlement rollback/adversarial receiver mock
test/
  Marketplace_hardened_test.js
  Production_profile_test.js
scripts/
  deploy.js
.github/workflows/
  ci.yml
```

## Requirements

The artifact keeps the Hardhat/Waffle test harness used by the research implementation. The research harness is intentionally pinned to the legacy Hardhat/Waffle stack used by the artifact. Use Node.js 22 for bit-for-bit-compatible tooling; the production-profile contracts themselves target Solidity 0.8.20. For a new production system, migrate the harness to a currently maintained toolchain before deployment.

```bash
npm install
npm run compile
npm test
```

Coverage:

```bash
npm run coverage
```

Gas report for the core regression suite:

```bash
npm run gas
```

Local governed-profile deployment:

```bash
npm run deploy:local
```

## Recommended release verification

Before creating a GitHub release/tag:

```bash
npm run compile
npm test
npm run coverage
```

For additional assurance, run a Solidity static analyzer such as Slither and add property/invariant fuzzing before any deployment with real funds. The paper intentionally does not treat unit tests or OpenZeppelin usage as formal verification.

## License and citation

Code is released under the MIT License. See [`CITATION.cff`](CITATION.cff) for the repository citation metadata.
