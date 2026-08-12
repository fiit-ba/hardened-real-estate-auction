# Security model

## On-chain guarantees targeted by the protocol

Subject to standard EVM execution and an admitted ERC-20 token, the marketplace is designed to enforce:

1. **Certificate escrow** - the marketplace owns the selected ERC-721 during an open auction.
2. **Correct token ID** - the stored token ID is the token transferred at settlement/refund.
3. **Monotonic bidding** - every accepted bid strictly exceeds the current highest bid.
4. **Bid custody** - the current highest bid is held by the marketplace.
5. **Displaced-bidder refund** - the previous highest bidder is refunded when a higher bid is accepted.
6. **Terminal settlement** - settlement/refund changes the auction to a terminal state and cannot be repeated.
7. **Atomic rollback** - if an external transfer during terminal settlement fails, the entire EVM transaction reverts.

## Governed profile

`GovernedMarketplace` adds two production-oriented controls:

- **Token admission**: only administrator-approved ERC-20 contracts can be selected for new auctions.
- **Exact transfer accounting**: the contract checks balance changes on inbound and outbound settlement transfers. This rejects fee-on-transfer tokens and other simple accounting mismatches even if such a token is accidentally admitted.

`VerifiedPropertyNFT` restricts minting to accounts with `ISSUER_ROLE` and stores only hashes/issuer identity on-chain.

## Explicitly out of scope

- An NFT does not itself establish or transfer legal real-estate title.
- The smart contracts do not verify cadastral records, liens, encumbrances, taxes, seller identity, or bidder eligibility.
- Same-address self-bidding is blocked; Sybil/shill bidding through related addresses is not.
- Rebasing, pausable, blacklistable, upgradeable, or malicious settlement tokens should not be admitted. Exact-balance checks reduce some failure modes but do not eliminate token-governance risk.
- No cross-chain fair exchange is provided.
- No formal verification or independent security audit is claimed.

## Production checklist

Before using the design outside a research environment:

- obtain independent smart-contract and legal audits;
- define the institution authorized to issue/revoke certificate attestations;
- define settlement-token admission/removal governance;
- use a multisig/timelock for governance if applicable;
- add credential/KYC eligibility where legally required;
- add invariant/fuzz campaigns and static analysis;
- deploy and monitor on a public testnet before any mainnet use;
- define incident response, pause/migration strategy, and registry reconciliation procedures.
