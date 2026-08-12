# Contributing

1. Create a focused branch and keep contract changes small.
2. Add or update tests for every state transition and failure path.
3. Run `npm run compile`, `npm test`, and `npm run coverage` before opening a pull request.
4. Do not weaken token-admission, access-control, escrow, or terminal-state checks without documenting the changed threat model.
5. Never commit private keys, RPC secrets, personal property data, or legal documents.
