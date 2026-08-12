# Changelog

## v1.0.0 - Public research artifact

Initial public release accompanying **A Hardened ERC-721/ERC-20 Auction Protocol for Tokenized Real-Estate Certificates**.

### Security and design changes

- Added explicit auction terminal states and stored ERC-721 token IDs.
- Switched ERC-20 interactions to OpenZeppelin `SafeERC20`.
- Added `ReentrancyGuard` to bid, settlement, and refund entry points.
- Renamed the public auction threshold to `openingBidFloor` to make its semantics explicit.
- Added a governed deployment profile with settlement-token admission and exact balance-delta checks.
- Added issuer-controlled property-certificate minting for the governed profile.
- Added adversarial token and receiver mocks plus expanded regression tests.
- Added CI, security-model documentation, reproducibility notes, citation metadata, and an MIT license.

The minimal research core is retained separately from the governed deployment profile so that measurements from the paper are not silently conflated with additional deployment controls.
