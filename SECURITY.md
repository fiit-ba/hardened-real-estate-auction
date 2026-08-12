# Security policy

This repository is a research prototype, not an audited production land-registry or payment system.

Please do **not** use the contracts with real property rights or real funds without an independent smart-contract audit, legal review, threat-model review, and deployment-specific controls.

Security-sensitive assumptions are documented in `docs/SECURITY_MODEL.md`. In particular:

- ERC-721 certificate transfer is not legal title transfer by itself.
- Production deployments should use `GovernedMarketplace` and `VerifiedPropertyNFT` rather than the permissionless benchmark profiles.
- Only reviewed settlement tokens with stable, value-preserving transfer semantics should be admitted.
- Sybil/shill bidding, identity verification, sanctions/AML, title disputes, liens, taxes, and registry finality are outside the smart-contract core.
